/* ============================================================================
   PROYECTO FINAL: TIENDA DEPORTIVA  (Base de Datos + Programación Web)
   Base de datos : TiendaProyecto (Microsoft SQL Server)
   Autor         : Genaro Daniel Cruz González
   Fecha         : Diciembre 2026

   CONTENIDO
     1) Creación de la base de datos
     2) Creación de tablas con campos PK y FK (más datos de catálogo)
     3) Procedimientos almacenados
     4) Control de transacciones (procedimiento usp_registrar_pedido)
     5) Triggers (y datos de ejemplo de pedidos)
     6) Creación y uso de usuarios con roles limitados (seguridad)
     7) Pruebas de cada punto
     8) Verificación de los objetos creados

   CÓMO EJECUTARLO
     - Abrir este archivo en SQL Server Management Studio (SSMS) y ejecutarlo
       COMPLETO (F5), con una conexión con permisos de administrador (sysadmin).
     - Si es la primera vez, el servidor debe aceptar autenticación SQL
       (modo mixto), porque se crean logins de SQL Server.

   ADVERTENCIA
     Este script ELIMINA y VUELVE A CREAR la base TiendaProyecto si ya existe,
     por lo que reemplaza cualquier dato que tuviera. Si hay una aplicación
     conectada, detenerla antes de ejecutarlo.
   ============================================================================ */


-- ============================================================================
-- 1) CREACIÓN DE LA BASE DE DATOS
-- ============================================================================
USE master;
GO

-- Si la base ya existe, se elimina para empezar desde cero.
IF DB_ID('TiendaProyecto') IS NOT NULL
BEGIN
    ALTER DATABASE TiendaProyecto SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TiendaProyecto;
END;
GO

CREATE DATABASE TiendaProyecto;
GO

USE TiendaProyecto;
GO


-- ============================================================================
-- 2) CREACIÓN DE TABLAS CON CAMPOS PK Y FK
--    Orden: primero las tablas que no dependen de otras y al final las que
--    tienen llaves foráneas.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Tabla cat_categorias: catálogo de categorías de productos
-- ---------------------------------------------------------------------------
CREATE TABLE cat_categorias (
    id_categoria INT IDENTITY(1,1) NOT NULL,     -- identificador generado automáticamente
    nombre       VARCHAR(50)       NOT NULL,

    CONSTRAINT PK_cat_categorias        PRIMARY KEY (id_categoria),
    CONSTRAINT UQ_cat_categorias_nombre UNIQUE (nombre)    -- no se repiten categorías
);
GO

-- ---------------------------------------------------------------------------
-- Tabla cat_marcas: catálogo de marcas
-- ---------------------------------------------------------------------------
CREATE TABLE cat_marcas (
    id_marca INT IDENTITY(1,1) NOT NULL,
    nombre   VARCHAR(50)       NOT NULL,

    CONSTRAINT PK_cat_marcas        PRIMARY KEY (id_marca),
    CONSTRAINT UQ_cat_marcas_nombre UNIQUE (nombre)
);
GO

-- ---------------------------------------------------------------------------
-- Tabla cat_productos: catálogo de productos (FK a categoría y marca)
-- ---------------------------------------------------------------------------
CREATE TABLE cat_productos (
    id_producto  INT IDENTITY(1,1) NOT NULL,
    nombre       VARCHAR(100)      NOT NULL,
    descripcion  VARCHAR(300)      NULL,
    precio       DECIMAL(10,2)     NOT NULL,
    stock        INT               NOT NULL CONSTRAINT DF_cat_productos_stock DEFAULT 0,
    imagen_url   VARCHAR(300)      NULL,
    id_categoria INT               NOT NULL,
    id_marca     INT               NOT NULL,

    CONSTRAINT PK_cat_productos           PRIMARY KEY (id_producto),
    CONSTRAINT CK_cat_productos_precio    CHECK (precio >= 0),    -- no hay precios negativos
    CONSTRAINT CK_cat_productos_stock     CHECK (stock >= 0),     -- no hay stock negativo
    CONSTRAINT FK_cat_productos_categoria FOREIGN KEY (id_categoria) REFERENCES cat_categorias (id_categoria),
    CONSTRAINT FK_cat_productos_marca     FOREIGN KEY (id_marca)     REFERENCES cat_marcas (id_marca)
);
GO

-- ---------------------------------------------------------------------------
-- Tabla clientes: clientes de la tienda (la contraseña se guarda como hash SHA-256)
-- ---------------------------------------------------------------------------
CREATE TABLE clientes (
    id_cliente INT IDENTITY(1,1) NOT NULL,
    nombre     VARCHAR(100)      NOT NULL,
    correo     VARCHAR(100)      NOT NULL,
    contrasena VARCHAR(255)      NOT NULL,
    telefono   VARCHAR(20)       NULL,
    direccion  VARCHAR(200)      NULL,

    CONSTRAINT PK_clientes        PRIMARY KEY (id_cliente),
    CONSTRAINT UQ_clientes_correo UNIQUE (correo)            -- el correo identifica al cliente en el login
);
GO

-- ---------------------------------------------------------------------------
-- Tabla pedidos: encabezado de cada pedido (FK a clientes)
--   total: lo calcula un trigger a partir del detalle (ver punto 5)
-- ---------------------------------------------------------------------------
CREATE TABLE pedidos (
    id_pedido  INT IDENTITY(1,1) NOT NULL,
    id_cliente INT               NOT NULL,
    fecha      DATETIME          NOT NULL CONSTRAINT DF_pedidos_fecha   DEFAULT GETDATE(),
    estatus    VARCHAR(20)       NOT NULL CONSTRAINT DF_pedidos_estatus DEFAULT 'Pendiente',
    total      DECIMAL(10,2)     NOT NULL CONSTRAINT DF_pedidos_total   DEFAULT 0,

    CONSTRAINT PK_pedidos         PRIMARY KEY (id_pedido),
    CONSTRAINT FK_pedidos_cliente FOREIGN KEY (id_cliente) REFERENCES clientes (id_cliente),
    CONSTRAINT CK_pedidos_estatus CHECK (estatus IN ('Pendiente', 'Pagado', 'Enviado', 'Cancelado')),
    CONSTRAINT CK_pedidos_total   CHECK (total >= 0)
);
GO

-- ---------------------------------------------------------------------------
-- Tabla detalle_pedido: productos de cada pedido (FK a pedidos y a cat_productos)
--   precio_unitario guarda el precio al momento de la compra
-- ---------------------------------------------------------------------------
CREATE TABLE detalle_pedido (
    id_detalle      INT IDENTITY(1,1) NOT NULL,
    id_pedido       INT               NOT NULL,
    id_producto     INT               NOT NULL,
    cantidad        INT               NOT NULL,
    precio_unitario DECIMAL(10,2)     NOT NULL,

    CONSTRAINT PK_detalle_pedido          PRIMARY KEY (id_detalle),
    CONSTRAINT FK_detalle_pedido_pedido   FOREIGN KEY (id_pedido)   REFERENCES pedidos (id_pedido),
    CONSTRAINT FK_detalle_pedido_producto FOREIGN KEY (id_producto) REFERENCES cat_productos (id_producto),
    CONSTRAINT UQ_detalle_pedido_prod     UNIQUE (id_pedido, id_producto),   -- un producto solo una vez por pedido
    CONSTRAINT CK_detalle_pedido_cantidad CHECK (cantidad > 0),
    CONSTRAINT CK_detalle_pedido_precio   CHECK (precio_unitario >= 0)
);
GO

-- ---------------------------------------------------------------------------
-- Datos de catálogo y clientes de ejemplo
-- (los pedidos de ejemplo se insertan después de crear los triggers, en el punto 5)
-- ---------------------------------------------------------------------------
INSERT INTO cat_categorias (nombre) VALUES ('Calzado'), ('Ropa'), ('Balones'), ('Accesorios');

INSERT INTO cat_marcas (nombre) VALUES ('Nike'), ('Adidas'), ('Puma'), ('Under Armour');

INSERT INTO cat_productos (nombre, descripcion, precio, stock, id_categoria, id_marca)
VALUES
('Tenis Running Pegasus',      'Tenis para correr',        1899.00, 15, 1, 1),
('Balón de fútbol Starlancer', 'Balón tamaño 5',            549.50, 30, 3, 2),
('Playera deportiva Dri-FIT',  'Playera de entrenamiento',  399.00, 40, 2, 1),
('Gorra Essentials',            NULL,                       299.00, 25, 4, 3);

-- Las contraseñas se guardan con hash SHA-256 (nunca en texto plano)
INSERT INTO clientes (nombre, correo, contrasena, telefono, direccion)
VALUES
('Ana López',  'ana@correo.com',  CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'ana1234'),  2), '6421234567', 'Calle Reforma 123'),
('Luis Pérez', 'luis@correo.com', CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'luis1234'), 2), NULL,         NULL);
GO


-- ============================================================================
-- 3) PROCEDIMIENTOS ALMACENADOS
--    Los errores propios se lanzan con THROW (números desde 50000).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- usp_productos_por_categoria: lista los productos de una categoría
-- ---------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE usp_productos_por_categoria
    @id_categoria INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.id_producto, p.nombre, p.precio, p.stock, m.nombre AS marca
    FROM cat_productos p
    INNER JOIN cat_marcas m ON m.id_marca = p.id_marca
    WHERE p.id_categoria = @id_categoria
    ORDER BY p.nombre;
END;
GO

-- ---------------------------------------------------------------------------
-- usp_registrar_cliente: registra un cliente nuevo con validaciones
--   Errores: 50001 faltan datos obligatorios, 50002 correo repetido
-- ---------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE usp_registrar_cliente
    @nombre     VARCHAR(100),
    @correo     VARCHAR(100),
    @contrasena VARCHAR(100),
    @telefono   VARCHAR(20)  = NULL,      -- parámetros opcionales
    @direccion  VARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Quitar espacios sobrantes al inicio y al final
    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @correo = LTRIM(RTRIM(@correo));

    -- Validar que los datos obligatorios vengan llenos
    IF ISNULL(@nombre, '') = '' OR ISNULL(@correo, '') = '' OR ISNULL(@contrasena, '') = ''
    BEGIN
        THROW 50001, 'Nombre, correo y contraseña son obligatorios.', 1;
    END;

    -- Validar que el correo no esté registrado
    IF EXISTS (SELECT 1 FROM clientes WHERE correo = @correo)
    BEGIN
        THROW 50002, 'Ya existe un cliente con ese correo.', 1;
    END;

    -- Insertar el cliente con la contraseña convertida a hash
    INSERT INTO clientes (nombre, correo, contrasena, telefono, direccion)
    VALUES (@nombre, @correo,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', @contrasena), 2),
            @telefono, @direccion);

    -- Devolver el id del cliente recién creado
    SELECT SCOPE_IDENTITY() AS id_cliente;
END;
GO

-- ---------------------------------------------------------------------------
-- usp_pedidos_por_cliente: pedidos de un cliente, con filtro opcional por estatus
--   Error: 50003 el cliente no existe
-- ---------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE usp_pedidos_por_cliente
    @id_cliente INT,
    @estatus    VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Validar que el cliente exista
    IF NOT EXISTS (SELECT 1 FROM clientes WHERE id_cliente = @id_cliente)
    BEGIN
        THROW 50003, 'El cliente no existe.', 1;
    END;

    -- Pedidos del cliente, con cuántos artículos tiene cada uno y su total calculado desde el detalle
    SELECT p.id_pedido, p.fecha, p.estatus, p.total,
           ISNULL(SUM(d.cantidad), 0) AS articulos,
           ISNULL(SUM(d.cantidad * d.precio_unitario), 0) AS total_calculado
    FROM pedidos p
    LEFT JOIN detalle_pedido d ON d.id_pedido = p.id_pedido
    WHERE p.id_cliente = @id_cliente
      AND (@estatus IS NULL OR p.estatus = @estatus)
    GROUP BY p.id_pedido, p.fecha, p.estatus, p.total
    ORDER BY p.fecha DESC, p.id_pedido DESC;
END;
GO


-- ============================================================================
-- 4) CONTROL DE TRANSACCIONES
--    usp_registrar_pedido guarda el pedido y su detalle en una sola operación:
--    con BEGIN TRANSACTION / COMMIT se guarda todo, y con ROLLBACK no se guarda nada.
--    Recibe los productos como JSON: [{"id_producto":2,"cantidad":3}, ...]
--    Errores: 50003 cliente inexistente, 50020 JSON inválido, 50021 lista vacía,
--             50022 datos de producto inválidos, 50023 producto inexistente,
--             50024 stock insuficiente
-- ============================================================================
CREATE OR ALTER PROCEDURE usp_registrar_pedido
    @id_cliente INT,
    @productos  NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;   -- si ocurre un error dentro de la transacción, se deshace todo

    DECLARE @id_pedido INT;
    DECLARE @mensaje NVARCHAR(200);
    DECLARE @items TABLE (id_producto INT PRIMARY KEY, cantidad INT NOT NULL);

    -- ===== Validaciones (antes de abrir la transacción) =====
    IF NOT EXISTS (SELECT 1 FROM clientes WHERE id_cliente = @id_cliente)
        THROW 50003, 'El cliente no existe.', 1;

    IF ISNULL(ISJSON(@productos), 0) <> 1
        THROW 50020, 'La lista de productos no es un JSON válido.', 1;

    IF EXISTS (SELECT 1
               FROM OPENJSON(@productos) WITH (id_producto INT '$.id_producto', cantidad INT '$.cantidad') j
               WHERE j.id_producto IS NULL OR j.cantidad IS NULL OR j.cantidad <= 0)
        THROW 50022, 'Cada producto necesita id_producto y una cantidad mayor a 0.', 1;

    -- Si un producto viene repetido en la lista, se suman sus cantidades
    INSERT INTO @items (id_producto, cantidad)
    SELECT id_producto, SUM(cantidad)
    FROM OPENJSON(@productos) WITH (id_producto INT '$.id_producto', cantidad INT '$.cantidad')
    GROUP BY id_producto;

    IF NOT EXISTS (SELECT 1 FROM @items)
        THROW 50021, 'El pedido debe incluir al menos un producto.', 1;

    IF EXISTS (SELECT 1 FROM @items i
               LEFT JOIN cat_productos p ON p.id_producto = i.id_producto
               WHERE p.id_producto IS NULL)
        THROW 50023, 'Alguno de los productos no existe.', 1;

    SELECT TOP 1 @mensaje = 'Stock insuficiente para ' + p.nombre + ' (disponible: ' + CAST(p.stock AS VARCHAR(10)) + ').'
    FROM @items i
    INNER JOIN cat_productos p ON p.id_producto = i.id_producto
    WHERE p.stock < i.cantidad;

    IF @mensaje IS NOT NULL
        THROW 50024, @mensaje, 1;

    -- ===== Transacción: o se guarda todo, o no se guarda nada =====
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO pedidos (id_cliente) VALUES (@id_cliente);   -- queda Pendiente por defecto
        SET @id_pedido = SCOPE_IDENTITY();

        -- El precio se toma del catálogo al momento de comprar;
        -- los triggers calculan el total del pedido y descuentan el stock
        INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario)
        SELECT @id_pedido, i.id_producto, i.cantidad, p.precio
        FROM @items i
        INNER JOIN cat_productos p ON p.id_producto = i.id_producto;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;   -- si algo falla, se deshace todo
        THROW;                                     -- vuelve a lanzar el error original
    END CATCH;

    -- Devuelve el pedido creado, con el total ya calculado por el trigger
    SELECT id_pedido, id_cliente, fecha, estatus, total
    FROM pedidos
    WHERE id_pedido = @id_pedido;
END;
GO


-- ============================================================================
-- 5) TRIGGERS
-- ============================================================================

-- ---------------------------------------------------------------------------
-- trg_detalle_actualiza_total: recalcula el total del pedido cuando se agrega,
-- modifica o quita un renglón del detalle.
--   inserted = filas nuevas o modificadas; deleted = filas borradas o anteriores a un cambio
-- ---------------------------------------------------------------------------
CREATE OR ALTER TRIGGER trg_detalle_actualiza_total
ON detalle_pedido
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE p
    SET p.total = ISNULL((SELECT SUM(d.cantidad * d.precio_unitario)
                          FROM detalle_pedido d
                          WHERE d.id_pedido = p.id_pedido), 0)
    FROM pedidos p
    WHERE p.id_pedido IN (SELECT id_pedido FROM inserted
                          UNION
                          SELECT id_pedido FROM deleted);
END;
GO

-- ---------------------------------------------------------------------------
-- trg_detalle_actualiza_stock: ajusta el stock cuando se agrega, modifica o quita
-- un renglón del detalle. Los renglones de pedidos cancelados se ignoran, porque
-- su stock ya fue devuelto. Error 50010: stock insuficiente.
-- ---------------------------------------------------------------------------
CREATE OR ALTER TRIGGER trg_detalle_actualiza_stock
ON detalle_pedido
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Cambio neto por producto: lo que sale del detalle (+) menos lo que entra (-)
    DECLARE @neto TABLE (id_producto INT PRIMARY KEY, delta INT);

    INSERT INTO @neto (id_producto, delta)
    SELECT id_producto, SUM(delta)
    FROM (
        SELECT d.id_producto, d.cantidad AS delta
        FROM deleted d
        INNER JOIN pedidos p ON p.id_pedido = d.id_pedido
        WHERE p.estatus <> 'Cancelado'
        UNION ALL
        SELECT i.id_producto, -i.cantidad
        FROM inserted i
        INNER JOIN pedidos p ON p.id_pedido = i.id_pedido
        WHERE p.estatus <> 'Cancelado'
    ) x
    GROUP BY id_producto;

    -- Si algún producto se quedaría con stock negativo, se cancela toda la operación
    IF EXISTS (SELECT 1
               FROM @neto n
               INNER JOIN cat_productos pr ON pr.id_producto = n.id_producto
               WHERE pr.stock + n.delta < 0)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50010, 'Stock insuficiente para completar la operación.', 1;
    END;

    UPDATE pr
    SET pr.stock = pr.stock + n.delta
    FROM cat_productos pr
    INNER JOIN @neto n ON n.id_producto = pr.id_producto;
END;
GO

-- ---------------------------------------------------------------------------
-- trg_pedidos_estatus: al cancelar un pedido devuelve su stock, y un pedido
-- cancelado ya no puede cambiar de estatus. Error 50011.
-- ---------------------------------------------------------------------------
CREATE OR ALTER TRIGGER trg_pedidos_estatus
ON pedidos
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actúa si se modificó la columna estatus (el trigger del total también actualiza pedidos)
    IF NOT UPDATE(estatus) RETURN;

    -- Cancelado es definitivo
    IF EXISTS (SELECT 1
               FROM deleted d
               INNER JOIN inserted i ON i.id_pedido = d.id_pedido
               WHERE d.estatus = 'Cancelado' AND i.estatus <> 'Cancelado')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50011, 'Un pedido cancelado ya no puede cambiar de estatus.', 1;
    END;

    -- Pedidos que acaban de pasar a Cancelado: devolver al inventario lo que tenían
    UPDATE pr
    SET pr.stock = pr.stock + t.cantidad
    FROM cat_productos pr
    INNER JOIN (SELECT dp.id_producto, SUM(dp.cantidad) AS cantidad
                FROM detalle_pedido dp
                INNER JOIN inserted i ON i.id_pedido = dp.id_pedido
                INNER JOIN deleted d  ON d.id_pedido = i.id_pedido
                WHERE i.estatus = 'Cancelado' AND d.estatus <> 'Cancelado'
                GROUP BY dp.id_producto) t ON t.id_producto = pr.id_producto;
END;
GO

-- ---------------------------------------------------------------------------
-- Datos de ejemplo de pedidos
-- Se insertan DESPUÉS de crear los triggers, para que el total de cada pedido y el
-- stock de los productos se calculen solos. El pedido 6 se inserta Cancelado, por lo
-- que no descuenta stock.
-- ---------------------------------------------------------------------------
INSERT INTO pedidos (id_cliente, estatus)
VALUES
(1, 'Pendiente'),   -- pedido 1
(2, 'Pendiente'),   -- pedido 2
(1, 'Pagado'),      -- pedido 3
(1, 'Pagado'),      -- pedido 4
(2, 'Enviado'),     -- pedido 5
(2, 'Cancelado');   -- pedido 6

INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario)
VALUES
(1, 1, 1, 1899.00),   -- pedido 1: tenis x1
(1, 4, 2,  299.00),   --           gorra x2
(2, 2, 1,  549.50),   -- pedido 2: balón x1
(3, 3, 3,  399.00),   -- pedido 3: playera x3
(4, 2, 2,  549.50),   -- pedido 4: balón x2
(4, 4, 1,  299.00),   --           gorra x1
(5, 2, 2,  549.50),   -- pedido 5: balón x2
(5, 3, 1,  399.00),   --           playera x1
(5, 1, 1, 1899.00),   --           tenis x1
(6, 1, 8, 1899.00);   -- pedido 6 (cancelado): tenis x8, no cuentan como vendidos
GO


-- ============================================================================
-- 6) CREACIÓN Y USO DE USUARIOS CON ROLES LIMITADOS (SEGURIDAD)
--    Login (servidor) -> usuario (base de datos) -> rol (permisos)
-- ============================================================================

-- Los logins se crean en master (nivel servidor). Las contraseñas son de práctica.
USE master;
GO

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'lg_api')
    CREATE LOGIN lg_api WITH PASSWORD = 'Api#Tienda2026', DEFAULT_DATABASE = TiendaProyecto;

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'lg_consulta')
    CREATE LOGIN lg_consulta WITH PASSWORD = 'Consulta#Tienda2026', DEFAULT_DATABASE = TiendaProyecto;

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'lg_ventas')
    CREATE LOGIN lg_ventas WITH PASSWORD = 'Ventas#Tienda2026', DEFAULT_DATABASE = TiendaProyecto;
GO

USE TiendaProyecto;
GO

-- Usuarios de la base de datos, ligados a cada login
IF DATABASE_PRINCIPAL_ID('usr_api')      IS NULL CREATE USER usr_api      FOR LOGIN lg_api;
IF DATABASE_PRINCIPAL_ID('usr_consulta') IS NULL CREATE USER usr_consulta FOR LOGIN lg_consulta;
IF DATABASE_PRINCIPAL_ID('usr_ventas')   IS NULL CREATE USER usr_ventas   FOR LOGIN lg_ventas;

-- Roles
IF DATABASE_PRINCIPAL_ID('rol_api')      IS NULL CREATE ROLE rol_api;
IF DATABASE_PRINCIPAL_ID('rol_consulta') IS NULL CREATE ROLE rol_consulta;
IF DATABASE_PRINCIPAL_ID('rol_ventas')   IS NULL CREATE ROLE rol_ventas;

-- Asignar cada usuario a su rol
ALTER ROLE rol_api      ADD MEMBER usr_api;
ALTER ROLE rol_consulta ADD MEMBER usr_consulta;
ALTER ROLE rol_ventas   ADD MEMBER usr_ventas;
GO

-- rol_api (lo usa la API): lee y modifica datos y ejecuta procedimientos, pero no puede crear ni borrar tablas
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_api;
GRANT EXECUTE ON SCHEMA::dbo TO rol_api;

-- rol_consulta: solo lectura, sin ver las contraseñas (DENY gana a GRANT)
GRANT SELECT ON SCHEMA::dbo TO rol_consulta;
DENY  SELECT ON dbo.clientes (contrasena) TO rol_consulta;
GRANT EXECUTE ON dbo.usp_productos_por_categoria TO rol_consulta;
GRANT EXECUTE ON dbo.usp_pedidos_por_cliente     TO rol_consulta;

-- rol_ventas: lee datos y modifica solo mediante procedimientos (no puede hacer INSERT/UPDATE/DELETE directos)
GRANT SELECT ON dbo.cat_categorias TO rol_ventas;
GRANT SELECT ON dbo.cat_marcas     TO rol_ventas;
GRANT SELECT ON dbo.cat_productos  TO rol_ventas;
GRANT SELECT ON dbo.pedidos        TO rol_ventas;
GRANT SELECT ON dbo.detalle_pedido TO rol_ventas;
GRANT SELECT ON dbo.clientes (id_cliente, nombre, correo, telefono, direccion) TO rol_ventas;   -- sin contrasena
GRANT EXECUTE ON dbo.usp_registrar_pedido        TO rol_ventas;
GRANT EXECUTE ON dbo.usp_registrar_cliente       TO rol_ventas;
GRANT EXECUTE ON dbo.usp_productos_por_categoria TO rol_ventas;
GRANT EXECUTE ON dbo.usp_pedidos_por_cliente     TO rol_ventas;
GO


-- ============================================================================
-- 7) PRUEBAS
--    Cada prueba que modifica datos se envuelve en una transacción que se deshace
--    (ROLLBACK), así la base queda con los datos de ejemplo. Las pruebas que deben
--    fallar usan TRY/CATCH para mostrar el error esperado sin detener el script.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 7.1) Punto 2: datos de ejemplo y relaciones (JOIN entre tablas)
-- ---------------------------------------------------------------------------
SELECT p.id_producto, p.nombre, p.precio, p.stock, c.nombre AS categoria, m.nombre AS marca
FROM cat_productos p
JOIN cat_categorias c ON c.id_categoria = p.id_categoria
JOIN cat_marcas m     ON m.id_marca     = p.id_marca;

-- Pedidos con el total calculado por el trigger y el total recalculado desde el detalle (deben coincidir)
SELECT p.id_pedido, c.nombre AS cliente, p.fecha, p.estatus, p.total,
       ISNULL(SUM(d.cantidad * d.precio_unitario), 0) AS total_desde_detalle
FROM pedidos p
JOIN clientes c ON c.id_cliente = p.id_cliente
LEFT JOIN detalle_pedido d ON d.id_pedido = p.id_pedido
GROUP BY p.id_pedido, c.nombre, p.fecha, p.estatus, p.total
ORDER BY p.id_pedido;

-- Detalle de los pedidos con subtotales
SELECT d.id_pedido, pr.nombre AS producto, d.cantidad, d.precio_unitario,
       d.cantidad * d.precio_unitario AS subtotal
FROM detalle_pedido d
JOIN cat_productos pr ON pr.id_producto = d.id_producto
ORDER BY d.id_pedido;

-- Stock actual (ya descontado por el trigger; los pedidos cancelados no cuentan)
SELECT id_producto, nombre, stock FROM cat_productos;
GO

-- Consultas de reportes con GROUP BY (las usa la API para las estadísticas)
-- Pedidos por cliente
SELECT c.nombre AS cliente, COUNT(p.id_pedido) AS total_pedidos
FROM clientes c
INNER JOIN pedidos p ON p.id_cliente = c.id_cliente
GROUP BY c.id_cliente, c.nombre
ORDER BY total_pedidos DESC;

-- Pedidos pendientes por cliente (mismo reporte con filtro de estatus)
SELECT c.nombre AS cliente, COUNT(p.id_pedido) AS total_pedidos
FROM clientes c
INNER JOIN pedidos p ON p.id_cliente = c.id_cliente
WHERE p.estatus = 'Pendiente'
GROUP BY c.id_cliente, c.nombre
ORDER BY total_pedidos DESC;

-- Unidades vendidas por producto, sin contar pedidos cancelados
SELECT pr.nombre, SUM(d.cantidad) AS unidades
FROM detalle_pedido d
JOIN pedidos p ON p.id_pedido = d.id_pedido
JOIN cat_productos pr ON pr.id_producto = d.id_producto
WHERE p.estatus <> 'Cancelado'
GROUP BY pr.nombre
ORDER BY unidades DESC;
GO

-- ---------------------------------------------------------------------------
-- 7.2) Punto 3: procedimientos almacenados
-- ---------------------------------------------------------------------------

-- usp_productos_por_categoria: productos de la categoría 3 (Balones)
EXEC usp_productos_por_categoria @id_categoria = 3;
GO

-- usp_registrar_cliente: registro correcto (se deshace al final para no dejar datos de prueba)
BEGIN TRANSACTION;
    EXEC usp_registrar_cliente @nombre = 'María Gómez', @correo = 'maria@correo.com',
                               @contrasena = 'maria1234', @telefono = '6429876543';
    SELECT id_cliente, nombre, correo, contrasena FROM clientes;   -- la contraseña se guardó como hash
ROLLBACK TRANSACTION;
GO

-- usp_registrar_cliente: correo repetido (error esperado 50002)
BEGIN TRY
    EXEC usp_registrar_cliente @nombre = 'Otra Persona', @correo = 'ana@correo.com', @contrasena = 'abc123';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
GO

-- usp_registrar_cliente: faltan datos (error esperado 50001)
BEGIN TRY
    EXEC usp_registrar_cliente @nombre = '', @correo = 'x@correo.com', @contrasena = 'abc';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
GO

-- usp_pedidos_por_cliente: todos los pedidos del cliente 1
EXEC usp_pedidos_por_cliente @id_cliente = 1;

-- usp_pedidos_por_cliente: solo los pedidos Pagados del cliente 1
EXEC usp_pedidos_por_cliente @id_cliente = 1, @estatus = 'Pagado';
GO

-- usp_pedidos_por_cliente: cliente que no existe (error esperado 50003)
BEGIN TRY
    EXEC usp_pedidos_por_cliente @id_cliente = 999;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
GO

-- ---------------------------------------------------------------------------
-- 7.3) Punto 4: control de transacciones
-- ---------------------------------------------------------------------------

-- Pedido válido (2 balones y 1 gorra): se registra, el total sale del trigger y el stock baja.
-- Al final se hace ROLLBACK para dejar los datos como estaban.
BEGIN TRANSACTION;
    EXEC usp_registrar_pedido @id_cliente = 1,
         @productos = N'[{"id_producto":2,"cantidad":2},{"id_producto":4,"cantidad":1}]';   -- total esperado: 1398.00
    SELECT 'Con el pedido' AS momento, id_producto, nombre, stock FROM cat_productos;
ROLLBACK TRANSACTION;
SELECT 'Después del ROLLBACK' AS momento, id_producto, nombre, stock FROM cat_productos;
GO

-- Producto repetido en la lista: se suman las cantidades (3 playeras, total esperado: 1197.00)
BEGIN TRANSACTION;
    EXEC usp_registrar_pedido @id_cliente = 2,
         @productos = N'[{"id_producto":3,"cantidad":1},{"id_producto":3,"cantidad":2}]';
ROLLBACK TRANSACTION;
GO

-- Stock insuficiente (error esperado 50024): no debe quedar ningún pedido nuevo
SELECT COUNT(*) AS pedidos_antes FROM pedidos;
BEGIN TRY
    EXEC usp_registrar_pedido @id_cliente = 1,
         @productos = N'[{"id_producto":2,"cantidad":1},{"id_producto":4,"cantidad":999}]';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
SELECT COUNT(*) AS pedidos_despues FROM pedidos;   -- debe ser el mismo número
GO

-- Cliente que no existe (error esperado 50003)
BEGIN TRY
    EXEC usp_registrar_pedido @id_cliente = 999, @productos = N'[{"id_producto":1,"cantidad":1}]';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
GO

-- Lista de productos vacía (error esperado 50021)
BEGIN TRY
    EXEC usp_registrar_pedido @id_cliente = 1, @productos = N'[]';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
GO

-- Demostración directa de ROLLBACK: se hacen cambios dentro de una transacción y se deshacen
SELECT 'Antes' AS momento, stock FROM cat_productos WHERE id_producto = 1;

BEGIN TRANSACTION;
    INSERT INTO pedidos (id_cliente) VALUES (1);
    INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario)
    VALUES (SCOPE_IDENTITY(), 1, 3, 1899.00);
    SELECT 'Dentro de la transacción' AS momento, stock FROM cat_productos WHERE id_producto = 1;   -- baja en 3
ROLLBACK TRANSACTION;

SELECT 'Después del ROLLBACK' AS momento, stock FROM cat_productos WHERE id_producto = 1;           -- vuelve al valor inicial
GO

-- ---------------------------------------------------------------------------
-- 7.4) Punto 5: triggers
-- ---------------------------------------------------------------------------

-- trg_detalle_actualiza_total: el total del pedido 2 cambia al agregar, modificar y quitar un renglón
BEGIN TRANSACTION;
    SELECT 'Inicial' AS momento, total FROM pedidos WHERE id_pedido = 2;

    INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario) VALUES (2, 4, 1, 299.00);
    SELECT 'Agregar 1 gorra' AS momento, total FROM pedidos WHERE id_pedido = 2;

    UPDATE detalle_pedido SET cantidad = 3 WHERE id_pedido = 2 AND id_producto = 4;
    SELECT 'Subir a 3 gorras' AS momento, total FROM pedidos WHERE id_pedido = 2;

    DELETE FROM detalle_pedido WHERE id_pedido = 2 AND id_producto = 4;
    SELECT 'Quitar las gorras' AS momento, total FROM pedidos WHERE id_pedido = 2;
ROLLBACK TRANSACTION;
GO

-- trg_detalle_actualiza_stock y trg_pedidos_estatus: el stock baja al agregar, se ajusta al
-- cambiar la cantidad y regresa al cancelar el pedido
BEGIN TRANSACTION;
    DECLARE @p INT;
    INSERT INTO pedidos (id_cliente) VALUES (1);
    SET @p = SCOPE_IDENTITY();

    SELECT 'Antes' AS momento, stock FROM cat_productos WHERE id_producto = 4;

    INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario) VALUES (@p, 4, 5, 299.00);
    SELECT 'Agregar 5' AS momento, stock FROM cat_productos WHERE id_producto = 4;

    UPDATE detalle_pedido SET cantidad = 2 WHERE id_pedido = @p AND id_producto = 4;
    SELECT 'Bajar a 2' AS momento, stock FROM cat_productos WHERE id_producto = 4;

    UPDATE pedidos SET estatus = 'Cancelado' WHERE id_pedido = @p;
    SELECT 'Cancelar el pedido' AS momento, stock FROM cat_productos WHERE id_producto = 4;
ROLLBACK TRANSACTION;
GO

-- trg_detalle_actualiza_stock: stock insuficiente (error esperado 50010, no se inserta nada)
BEGIN TRY
    INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario) VALUES (2, 4, 999, 299.00);
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
GO

-- trg_pedidos_estatus: un pedido cancelado no puede cambiar de estatus (error esperado 50011)
BEGIN TRY
    UPDATE pedidos SET estatus = 'Pendiente' WHERE id_pedido = 6;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error, ERROR_MESSAGE() AS mensaje;
END CATCH;
GO

-- ---------------------------------------------------------------------------
-- 7.5) Punto 6: usuarios con roles limitados
--      EXECUTE AS USER permite probar los permisos de cada usuario; REVERT regresa al usuario original.
-- ---------------------------------------------------------------------------

-- Qué usuario quedó en cada rol
SELECT r.name AS rol, m.name AS usuario
FROM sys.database_role_members rm
INNER JOIN sys.database_principals r ON r.principal_id = rm.role_principal_id
INNER JOIN sys.database_principals m ON m.principal_id = rm.member_principal_id
WHERE r.name LIKE 'rol[_]%';
GO

-- usr_consulta: solo lectura y sin ver contraseñas
EXECUTE AS USER = 'usr_consulta';
    SELECT USER_NAME() AS usuario_actual;
    SELECT TOP 3 id_producto, nombre, precio FROM cat_productos;      -- permitido
    SELECT id_cliente, nombre, correo FROM clientes;                  -- permitido
    EXEC usp_productos_por_categoria @id_categoria = 3;               -- permitido

    BEGIN TRY
        SELECT contrasena FROM clientes;                              -- DENEGADO (columna bloqueada)
    END TRY
    BEGIN CATCH
        SELECT 'DENEGADO: leer contrasena' AS prueba, ERROR_MESSAGE() AS mensaje;
    END CATCH;

    BEGIN TRY
        INSERT INTO cat_marcas (nombre) VALUES ('Prueba');            -- DENEGADO
    END TRY
    BEGIN CATCH
        SELECT 'DENEGADO: INSERT' AS prueba, ERROR_MESSAGE() AS mensaje;
    END CATCH;

    BEGIN TRY
        DELETE FROM pedidos WHERE id_pedido = 1;                      -- DENEGADO
    END TRY
    BEGIN CATCH
        SELECT 'DENEGADO: DELETE' AS prueba, ERROR_MESSAGE() AS mensaje;
    END CATCH;
REVERT;
GO

-- usr_ventas: modifica solo mediante procedimientos
EXECUTE AS USER = 'usr_ventas';
    SELECT USER_NAME() AS usuario_actual;
    SELECT id_pedido, estatus, total FROM pedidos;                    -- permitido

    BEGIN TRY
        INSERT INTO pedidos (id_cliente) VALUES (1);                  -- DENEGADO (directo a la tabla)
    END TRY
    BEGIN CATCH
        SELECT 'DENEGADO: INSERT directo en pedidos' AS prueba, ERROR_MESSAGE() AS mensaje;
    END CATCH;

    -- Por el procedimiento sí puede (se deshace para no dejar datos de prueba)
    BEGIN TRANSACTION;
        EXEC usp_registrar_pedido @id_cliente = 1, @productos = N'[{"id_producto":3,"cantidad":1}]';   -- permitido
    ROLLBACK TRANSACTION;
REVERT;
GO

-- usr_api: el usuario que usa la aplicación
EXECUTE AS USER = 'usr_api';
    SELECT USER_NAME() AS usuario_actual;
    SELECT COUNT(*) AS total_clientes FROM clientes;                  -- permitido

    BEGIN TRANSACTION;
        INSERT INTO cat_marcas (nombre) VALUES ('Prueba');            -- permitido (se deshace)
    ROLLBACK TRANSACTION;

    BEGIN TRY
        EXEC('CREATE TABLE tabla_prueba (id INT)');                   -- DENEGADO (no puede crear tablas)
    END TRY
    BEGIN CATCH
        SELECT 'DENEGADO: CREATE TABLE' AS prueba, ERROR_MESSAGE() AS mensaje;
    END CATCH;
REVERT;
GO


-- ============================================================================
-- 8) VERIFICACIÓN DE LOS OBJETOS CREADOS
-- ============================================================================
USE TiendaProyecto;
GO

SELECT name AS tabla FROM sys.tables ORDER BY name;                                       -- 6 tablas
SELECT name AS procedimiento FROM sys.procedures ORDER BY name;                           -- 4 procedimientos
SELECT name AS trigger_, OBJECT_NAME(parent_id) AS tabla FROM sys.triggers ORDER BY name; -- 3 triggers

SELECT fk.name AS llave_foranea,
       OBJECT_NAME(fk.parent_object_id)     AS tabla,
       OBJECT_NAME(fk.referenced_object_id) AS referencia
FROM sys.foreign_keys fk
ORDER BY tabla;                                                                           -- 5 llaves foráneas
GO