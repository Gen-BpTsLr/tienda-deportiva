const express = require("express");
const sql = require("mssql");
const cors = require("cors");
const jwt = require("jsonwebtoken");

const app = express();
app.use(cors());
app.use(express.json());

// SQL Server
const dbConfig = {
  user: "lg_api",                 // usuario SQL Server
  password: "Api#Tienda2026",         // contraseña
  server: "localhost",
  database: "TiendaProyecto", // nuestra base de datos
  options: {
    encrypt: false,
    trustServerCertificate: true
  }
};

// Manejo de errores comunes de SQL Server
// 2627 / 2601 = valor repetido en una columna UNIQUE (ej. correo)
// 547 = viola una FOREIGN KEY o un CHECK
function manejarError(res, err) {
  console.error(err.message);
  // Errores con código HTTP propio (ej. pedido no encontrado)
  if (err.http) {
    return res.status(err.http).send(err.message);
  }
  // Errores lanzados con THROW desde los procedimientos y triggers (números 50000 en adelante)
  if (err.number >= 50000 && err.number < 51000) {
    return res.status(400).send("⚠️ " + err.message);
  }
  if (err.number === 2627 || err.number === 2601) {
    return res.status(409).send("⚠️ Ya existe un registro con ese valor (por ejemplo, un correo repetido)");
  }
  if (err.number === 547) {
    return res.status(409).send("⚠️ No se puede completar: hay datos inválidos o el registro está relacionado con otros");
  }
  res.status(500).send(err.message);
}

// Crea un error con código HTTP propio para responder con el mensaje adecuado
function errorHttp(status, mensaje) {
  const e = new Error(mensaje);
  e.http = status;
  return e;
}

/*=======================================================
 LOGIN (clientes)
=======================================================*/
app.post("/login", async (req, res) => {
  const { correo, password } = req.body;

  if (!correo || !password) {
    return res.status(400).json({ success: false, message: "⚠️ Correo y contraseña son obligatorios" });
  }

  try {
    let pool = await sql.connect(dbConfig);

    // La contraseña se guarda como hash SHA-256, así que comparamos hash contra hash
    let result = await pool.request()
      .input("Correo", sql.VarChar(100), correo)
      .input("Password", sql.VarChar(100), password)
      .query(`
        SELECT id_cliente, nombre, correo
        FROM clientes
        WHERE correo = @Correo
          AND contrasena = CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', @Password), 2)
      `);

    if (result.recordset.length > 0) {
      const user = result.recordset[0];
      const token = jwt.sign({ id: user.id_cliente, nombre: user.nombre }, "mi_clave_secreta", { expiresIn: "1h" });
      console.log("Token generado:", token);

      res.json({
        success: true,
        message: `✅ Bienvenido ${user.nombre}`,
        usuario: user,
        token
      });
    } else {
      res.status(401).json({
        success: false,
        message: "❌ Correo o contraseña incorrectos"
      });
    }
  } catch (err) {
    manejarError(res, err);
  }
});

/*=======================================================
 CRUD de CLIENTES
=======================================================*/

// Obtener todos los clientes (nunca se devuelve la contraseña)
app.get("/clientes", async (req, res) => {
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request().query(`
      SELECT id_cliente, nombre, correo, telefono, direccion
      FROM clientes
      ORDER BY id_cliente
    `);
    res.json(result.recordset);
  } catch (err) {
    manejarError(res, err);
  }
});

// Obtener un cliente por ID
app.get("/clientes/:id", async (req, res) => {
  const { id } = req.params;
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_cliente", sql.Int, id)
      .query(`
        SELECT id_cliente, nombre, correo, telefono, direccion
        FROM clientes
        WHERE id_cliente = @id_cliente
      `);

    if (result.recordset.length === 0) {
      res.status(404).send("Cliente no encontrado");
    } else {
      res.json(result.recordset[0]);
    }
  } catch (err) {
    manejarError(res, err);
  }
});

// Crear cliente
app.post("/clientes", async (req, res) => {
  const { nombre, correo, contrasena, telefono, direccion } = req.body;

  if (!nombre || !correo || !contrasena) {
    return res.status(400).send("Nombre, correo y contraseña son obligatorios");
  }

  try {
    let pool = await sql.connect(dbConfig);
    await pool.request()
      .input("nombre", sql.VarChar(100), nombre)
      .input("correo", sql.VarChar(100), correo)
      .input("contrasena", sql.VarChar(100), contrasena)
      .input("telefono", sql.VarChar(20), telefono || null)
      .input("direccion", sql.VarChar(200), direccion || null)
      .query(`
        INSERT INTO clientes (nombre, correo, contrasena, telefono, direccion)
        VALUES (@nombre, @correo, CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', @contrasena), 2), @telefono, @direccion)
      `);
    res.send("✅ Cliente agregado");
  } catch (err) {
    manejarError(res, err);
  }
});

// Actualizar cliente (la contraseña no se modifica aquí)
app.put("/clientes/:id", async (req, res) => {
  const { id } = req.params;
  const { nombre, correo, telefono, direccion } = req.body;

  if (!nombre || !correo) {
    return res.status(400).send("Nombre y correo son obligatorios");
  }

  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_cliente", sql.Int, id)
      .input("nombre", sql.VarChar(100), nombre)
      .input("correo", sql.VarChar(100), correo)
      .input("telefono", sql.VarChar(20), telefono || null)
      .input("direccion", sql.VarChar(200), direccion || null)
      .query(`
        UPDATE clientes
        SET nombre = @nombre, correo = @correo, telefono = @telefono, direccion = @direccion
        WHERE id_cliente = @id_cliente
      `);

    if (result.rowsAffected[0] === 0) {
      return res.status(404).send("Cliente no encontrado");
    }
    res.send("✅ Cliente actualizado");
  } catch (err) {
    manejarError(res, err);
  }
});

// Eliminar cliente (falla si tiene pedidos)
app.delete("/clientes/:id", async (req, res) => {
  const { id } = req.params;
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_cliente", sql.Int, id)
      .query("DELETE FROM clientes WHERE id_cliente = @id_cliente");

    if (result.rowsAffected[0] === 0) {
      return res.status(404).send("Cliente no encontrado");
    }
    res.send("✅ Cliente eliminado");
  } catch (err) {
    manejarError(res, err);
  }
});

/*=======================================================
 CATÁLOGOS (solo lectura, para llenar listas desplegables)
=======================================================*/
app.get("/categorias", async (req, res) => {
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request().query("SELECT id_categoria, nombre FROM cat_categorias ORDER BY nombre");
    res.json(result.recordset);
  } catch (err) {
    manejarError(res, err);
  }
});

app.get("/marcas", async (req, res) => {
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request().query("SELECT id_marca, nombre FROM cat_marcas ORDER BY nombre");
    res.json(result.recordset);
  } catch (err) {
    manejarError(res, err);
  }
});

/*=======================================================
 CRUD de PRODUCTOS (cat_productos)
=======================================================*/

// Consulta base: trae también el nombre de la categoría y de la marca
const SELECT_PRODUCTOS = `
  SELECT p.id_producto, p.nombre, p.descripcion, p.precio, p.stock, p.imagen_url,
         p.id_categoria, c.nombre AS categoria,
         p.id_marca, m.nombre AS marca
  FROM cat_productos p
  INNER JOIN cat_categorias c ON c.id_categoria = p.id_categoria
  INNER JOIN cat_marcas m ON m.id_marca = p.id_marca
`;

// Obtener todos los productos
app.get("/productos", async (req, res) => {
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request().query(SELECT_PRODUCTOS + " ORDER BY p.id_producto");
    res.json(result.recordset);
  } catch (err) {
    manejarError(res, err);
  }
});

// Obtener un producto por ID
app.get("/productos/:id", async (req, res) => {
  const { id } = req.params;
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_producto", sql.Int, id)
      .query(SELECT_PRODUCTOS + " WHERE p.id_producto = @id_producto");

    if (result.recordset.length === 0) {
      res.status(404).send("Producto no encontrado");
    } else {
      res.json(result.recordset[0]);
    }
  } catch (err) {
    manejarError(res, err);
  }
});

// Crear producto
app.post("/productos", async (req, res) => {
  const { nombre, descripcion, precio, stock, imagen_url, id_categoria, id_marca } = req.body;

  if (!nombre || precio == null || !id_categoria || !id_marca) {
    return res.status(400).send("Nombre, precio, categoría y marca son obligatorios");
  }

  try {
    let pool = await sql.connect(dbConfig);
    await pool.request()
      .input("nombre", sql.VarChar(100), nombre)
      .input("descripcion", sql.VarChar(300), descripcion || null)
      .input("precio", sql.Decimal(10, 2), precio)
      .input("stock", sql.Int, stock || 0)
      .input("imagen_url", sql.VarChar(300), imagen_url || null)
      .input("id_categoria", sql.Int, id_categoria)
      .input("id_marca", sql.Int, id_marca)
      .query(`
        INSERT INTO cat_productos (nombre, descripcion, precio, stock, imagen_url, id_categoria, id_marca)
        VALUES (@nombre, @descripcion, @precio, @stock, @imagen_url, @id_categoria, @id_marca)
      `);
    res.send("✅ Producto agregado");
  } catch (err) {
    manejarError(res, err);
  }
});

// Actualizar producto
app.put("/productos/:id", async (req, res) => {
  const { id } = req.params;
  const { nombre, descripcion, precio, stock, imagen_url, id_categoria, id_marca } = req.body;

  if (!nombre || precio == null || !id_categoria || !id_marca) {
    return res.status(400).send("Nombre, precio, categoría y marca son obligatorios");
  }

  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_producto", sql.Int, id)
      .input("nombre", sql.VarChar(100), nombre)
      .input("descripcion", sql.VarChar(300), descripcion || null)
      .input("precio", sql.Decimal(10, 2), precio)
      .input("stock", sql.Int, stock || 0)
      .input("imagen_url", sql.VarChar(300), imagen_url || null)
      .input("id_categoria", sql.Int, id_categoria)
      .input("id_marca", sql.Int, id_marca)
      .query(`
        UPDATE cat_productos
        SET nombre = @nombre, descripcion = @descripcion, precio = @precio, stock = @stock,
            imagen_url = @imagen_url, id_categoria = @id_categoria, id_marca = @id_marca
        WHERE id_producto = @id_producto
      `);

    if (result.rowsAffected[0] === 0) {
      return res.status(404).send("Producto no encontrado");
    }
    res.send("✅ Producto actualizado");
  } catch (err) {
    manejarError(res, err);
  }
});

// Eliminar producto (falla si ya aparece en algún pedido)
app.delete("/productos/:id", async (req, res) => {
  const { id } = req.params;
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_producto", sql.Int, id)
      .query("DELETE FROM cat_productos WHERE id_producto = @id_producto");

    if (result.rowsAffected[0] === 0) {
      return res.status(404).send("Producto no encontrado");
    }
    res.send("✅ Producto eliminado");
  } catch (err) {
    manejarError(res, err);
  }
});

/*=======================================================
 CRUD de PEDIDOS (con detalle de productos)
=======================================================*/

const ESTATUS_VALIDOS = ["Pendiente", "Pagado", "Enviado", "Cancelado"];

// Consulta base: trae también el nombre del cliente
const SELECT_PEDIDOS = `
  SELECT p.id_pedido, p.id_cliente, c.nombre AS cliente, p.fecha, p.estatus, p.total
  FROM pedidos p
  INNER JOIN clientes c ON c.id_cliente = p.id_cliente
`;

// Valida la lista de productos y suma los repetidos
// Devuelve null si la lista está vacía o tiene datos inválidos
function normalizarProductos(productos) {
  if (!Array.isArray(productos) || productos.length === 0) return null;
  const mapa = new Map();
  for (const p of productos) {
    const id = Number(p.id_producto);
    const cant = Number(p.cantidad);
    if (!Number.isInteger(id) || id <= 0 || !Number.isInteger(cant) || cant <= 0) return null;
    mapa.set(id, (mapa.get(id) || 0) + cant);
  }
  return Array.from(mapa, ([id_producto, cantidad]) => ({ id_producto, cantidad }));
}

// Deshace una transacción sin fallar si ya se había deshecho
async function deshacer(tx) {
  if (!tx) return;
  try { await tx.rollback(); } catch (e) { /* ya estaba deshecha */ }
}

// Obtener todos los pedidos
app.get("/pedidos", async (req, res) => {
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request().query(SELECT_PEDIDOS + " ORDER BY p.id_pedido DESC");
    res.json(result.recordset);
  } catch (err) {
    manejarError(res, err);
  }
});

// Obtener un pedido por ID
app.get("/pedidos/:id", async (req, res) => {
  const { id } = req.params;
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_pedido", sql.Int, id)
      .query(SELECT_PEDIDOS + " WHERE p.id_pedido = @id_pedido");

    if (result.recordset.length === 0) {
      res.status(404).send("Pedido no encontrado");
    } else {
      res.json(result.recordset[0]);
    }
  } catch (err) {
    manejarError(res, err);
  }
});

// Obtener el detalle de un pedido
app.get("/pedidos/:id/detalle", async (req, res) => {
  const { id } = req.params;
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_pedido", sql.Int, id)
      .query(`
        SELECT d.id_producto, pr.nombre AS producto, d.cantidad, d.precio_unitario,
               d.cantidad * d.precio_unitario AS subtotal
        FROM detalle_pedido d
        INNER JOIN cat_productos pr ON pr.id_producto = d.id_producto
        WHERE d.id_pedido = @id_pedido
        ORDER BY pr.nombre
      `);
    res.json(result.recordset);
  } catch (err) {
    manejarError(res, err);
  }
});

// Crear pedido completo: cliente + productos
// Usa el procedimiento almacenado usp_registrar_pedido
app.post("/pedidos", async (req, res) => {
  const { id_cliente } = req.body;
  const productos = normalizarProductos(req.body.productos);

  if (!id_cliente || !productos) {
    return res.status(400).send("El cliente y al menos un producto (con cantidad mayor a 0) son obligatorios");
  }

  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_cliente", sql.Int, id_cliente)
      .input("productos", sql.NVarChar(sql.MAX), JSON.stringify(productos))
      .execute("usp_registrar_pedido");

    const pedido = result.recordset[0];
    res.send(`✅ Pedido #${pedido.id_pedido} registrado. Total: $${Number(pedido.total).toFixed(2)}`);
  } catch (err) {
    manejarError(res, err);
  }
});

// Editar un pedido Pendiente: cambia el cliente y reemplaza sus productos
// Los triggers devuelven el stock anterior y descuentan el nuevo, y recalculan el total
app.put("/pedidos/:id", async (req, res) => {
  const { id } = req.params;
  const { id_cliente } = req.body;
  const productos = normalizarProductos(req.body.productos);

  if (!id_cliente || !productos) {
    return res.status(400).send("El cliente y al menos un producto (con cantidad mayor a 0) son obligatorios");
  }

  let tx;
  try {
    let pool = await sql.connect(dbConfig);
    tx = new sql.Transaction(pool);
    await tx.begin();

    const pedido = await new sql.Request(tx)
      .input("id_pedido", sql.Int, id)
      .query("SELECT estatus FROM pedidos WHERE id_pedido = @id_pedido");

    if (pedido.recordset.length === 0) throw errorHttp(404, "Pedido no encontrado");
    if (pedido.recordset[0].estatus !== "Pendiente") {
      throw errorHttp(409, "⚠️ Solo se pueden editar pedidos Pendientes");
    }

    await new sql.Request(tx)
      .input("id_pedido", sql.Int, id)
      .input("id_cliente", sql.Int, id_cliente)
      .query("UPDATE pedidos SET id_cliente = @id_cliente WHERE id_pedido = @id_pedido");

    await new sql.Request(tx)
      .input("id_pedido", sql.Int, id)
      .query("DELETE FROM detalle_pedido WHERE id_pedido = @id_pedido");

    for (const item of productos) {
      const r = await new sql.Request(tx)
        .input("id_pedido", sql.Int, id)
        .input("id_producto", sql.Int, item.id_producto)
        .input("cantidad", sql.Int, item.cantidad)
        .query(`
          INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario)
          SELECT @id_pedido, id_producto, @cantidad, precio
          FROM cat_productos
          WHERE id_producto = @id_producto
        `);
      if (r.rowsAffected[0] === 0) {
        throw errorHttp(400, `⚠️ El producto ${item.id_producto} no existe`);
      }
    }

    await tx.commit();
    res.send("✅ Pedido actualizado");
  } catch (err) {
    await deshacer(tx);
    manejarError(res, err);
  }
});

// Cambiar solo el estatus de un pedido (se usa desde la lista de cada fila)
// El trigger devuelve el stock al cancelar y no permite reactivar un pedido cancelado
app.put("/pedidos/:id/estatus", async (req, res) => {
  const { id } = req.params;
  const { estatus } = req.body;

  if (!ESTATUS_VALIDOS.includes(estatus)) {
    return res.status(400).send("Estatus inválido");
  }

  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("id_pedido", sql.Int, id)
      .input("estatus", sql.VarChar(20), estatus)
      .query("UPDATE pedidos SET estatus = @estatus WHERE id_pedido = @id_pedido");

    if (result.rowsAffected[0] === 0) {
      return res.status(404).send("Pedido no encontrado");
    }
    res.send(`✅ Estatus actualizado a ${estatus}`);
  } catch (err) {
    manejarError(res, err);
  }
});

// Eliminar pedido (solo Pendiente o Cancelado); se borra primero su detalle
app.delete("/pedidos/:id", async (req, res) => {
  const { id } = req.params;

  let tx;
  try {
    let pool = await sql.connect(dbConfig);
    tx = new sql.Transaction(pool);
    await tx.begin();

    const pedido = await new sql.Request(tx)
      .input("id_pedido", sql.Int, id)
      .query("SELECT estatus FROM pedidos WHERE id_pedido = @id_pedido");

    if (pedido.recordset.length === 0) throw errorHttp(404, "Pedido no encontrado");
    if (!["Pendiente", "Cancelado"].includes(pedido.recordset[0].estatus)) {
      throw errorHttp(409, "⚠️ Solo se pueden eliminar pedidos Pendientes o Cancelados");
    }

    await new sql.Request(tx)
      .input("id_pedido", sql.Int, id)
      .query("DELETE FROM detalle_pedido WHERE id_pedido = @id_pedido");

    await new sql.Request(tx)
      .input("id_pedido", sql.Int, id)
      .query("DELETE FROM pedidos WHERE id_pedido = @id_pedido");

    await tx.commit();
    res.send("✅ Pedido eliminado");
  } catch (err) {
    await deshacer(tx);
    manejarError(res, err);
  }
});

/*=======================================================
 ESTADÍSTICAS Y REPORTES
=======================================================*/

// Pedidos por cliente (solo clientes con al menos un pedido), filtro opcional por estatus
app.get("/estadisticas/pedidos", async (req, res) => {
  const { estatus } = req.query;

  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request()
      .input("estatus", sql.VarChar(20), estatus || null)
      .query(`
        SELECT c.nombre AS cliente, COUNT(p.id_pedido) AS total_pedidos
        FROM clientes c
        INNER JOIN pedidos p ON p.id_cliente = c.id_cliente
        WHERE (@estatus IS NULL OR p.estatus = @estatus)
        GROUP BY c.id_cliente, c.nombre
        ORDER BY total_pedidos DESC
      `);
    res.json(result.recordset);
  } catch (err) {
    manejarError(res, err);
  }
});

// Parte común de las tres consultas: solo cuenta ventas de pedidos no cancelados
const VENTAS_VALIDAS = `
  FROM detalle_pedido d
  INNER JOIN pedidos p ON p.id_pedido = d.id_pedido
  INNER JOIN cat_productos pr ON pr.id_producto = d.id_producto
  INNER JOIN cat_categorias c ON c.id_categoria = pr.id_categoria
  INNER JOIN cat_marcas m ON m.id_marca = pr.id_marca
  WHERE p.estatus <> 'Cancelado'
`;

// Producto, categoría y marca más vendidos (en unidades)
app.get("/estadisticas/mas-vendidos", async (req, res) => {
  try {
    let pool = await sql.connect(dbConfig);
    let result = await pool.request().query(`
      SELECT TOP 1 pr.id_producto, pr.nombre, c.nombre AS categoria, m.nombre AS marca,
             SUM(d.cantidad) AS unidades_vendidas
      ${VENTAS_VALIDAS}
      GROUP BY pr.id_producto, pr.nombre, c.nombre, m.nombre
      ORDER BY unidades_vendidas DESC, pr.nombre;

      SELECT TOP 1 c.id_categoria, c.nombre, SUM(d.cantidad) AS unidades_vendidas
      ${VENTAS_VALIDAS}
      GROUP BY c.id_categoria, c.nombre
      ORDER BY unidades_vendidas DESC, c.nombre;

      SELECT TOP 1 m.id_marca, m.nombre, SUM(d.cantidad) AS unidades_vendidas
      ${VENTAS_VALIDAS}
      GROUP BY m.id_marca, m.nombre
      ORDER BY unidades_vendidas DESC, m.nombre;
    `);

    // Cada SELECT llega como un resultado distinto, en el mismo orden
    const [producto, categoria, marca] = result.recordsets;

    if (producto.length === 0) {
      return res.status(404).send("Aún no hay ventas registradas");
    }

    res.json({
      producto: producto[0],
      categoria: categoria[0],
      marca: marca[0]
    });
  } catch (err) {
    manejarError(res, err);
  }
});

// 🔹 Iniciar servidor
app.listen(5000, () => {
  console.log("🚀 API corriendo en http://localhost:5000");
});