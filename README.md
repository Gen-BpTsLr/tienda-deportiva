# Tienda Deportiva

Proyecto final de **Programación Web** (integrado con el proyecto de **Base de Datos**).
Aplicación web para administrar una tienda de productos deportivos: inicio de sesión, panel principal con estadísticas, CRUD de clientes, productos y pedidos, y una gráfica de pedidos por cliente. Todo funciona sobre una API propia que consulta una base de datos propia en SQL Server.

**Autor:** Genaro Daniel Cruz González

## Tecnologías

- **Frontend:** HTML5, Bootstrap 5, JavaScript (`fetch`), DataTables, Chart.js
- **Backend (API REST):** Node.js, Express, `mssql`, `cors`, `jsonwebtoken`
- **Base de datos:** Microsoft SQL Server (base `TiendaProyecto`)

## Funcionalidades

- **Login** con token JWT. Las contraseñas se guardan como hash SHA-256, nunca en texto plano.
- **Página principal (dashboard):** producto, categoría y marca más vendidos (en unidades, sin contar pedidos cancelados) y los últimos pedidos.
- **Clientes y productos:** altas, consultas, cambios y bajas con tablas dinámicas.
- **Pedidos:**
  - Se arman como un carrito: cliente, productos y cantidades, con el total en vista previa.
  - El detalle de cada pedido se consulta en una ventana, con productos, precios y subtotales.
  - El estatus (Pendiente, Pagado, Enviado, Cancelado) se cambia directamente desde la tabla.
- **Gráfica:** clientes con pedidos, filtrable por estatus.

### Reglas de negocio

- El total del pedido lo calcula la base de datos (trigger) y el stock se descuenta al agregar productos.
- Al cancelar un pedido (o quitarle productos) el stock regresa. Un pedido cancelado ya no puede cambiar de estatus.
- Solo se pueden editar pedidos Pendientes, y solo se pueden eliminar pedidos Pendientes o Cancelados.

## Base de datos

El script `database/TiendaProyecto.sql` crea todo lo necesario:

- **Tablas** con llaves primarias y foráneas: `cat_categorias`, `cat_marcas`, `cat_productos`, `clientes`, `pedidos` y `detalle_pedido`.
- **Procedimientos almacenados:** `usp_productos_por_categoria`, `usp_registrar_cliente`, `usp_pedidos_por_cliente` y `usp_registrar_pedido`.
- **Control de transacciones:** `usp_registrar_pedido` guarda el pedido y su detalle con `BEGIN TRANSACTION`, `COMMIT` y `ROLLBACK`.
- **Triggers:** `trg_detalle_actualiza_total`, `trg_detalle_actualiza_stock` y `trg_pedidos_estatus`.
- **Seguridad:** logins, usuarios y roles con permisos limitados (`rol_api`, `rol_consulta` y `rol_ventas`). La API se conecta con el usuario `lg_api`, no con `sa`.

## Requisitos

- [Node.js](https://nodejs.org/) (versión LTS)
- SQL Server (por ejemplo, la edición Express) con **autenticación mixta** y el protocolo **TCP/IP habilitado en el puerto 1433**
- SQL Server Management Studio (SSMS)
- Un navegador web. Opcional: Visual Studio Code con la extensión Live Server

## Instalación y uso

1. **Descargar el proyecto:** con el botón *Code → Download ZIP* de GitHub, o clonándolo:
   ```bash
   git clone https://github.com/Gen-BpTsLr/tienda-deportiva.git
   cd tienda-deportiva
   ```
2. **Crear la base de datos:** abre `database/TiendaProyecto.sql` en SSMS y ejecútalo completo. Crea la base, las tablas, los datos de prueba, los procedimientos, los triggers y los usuarios con sus roles.
3. **Revisar la conexión:** en `server_tienda.js`, el objeto `dbConfig` ya trae el usuario `lg_api` creado por el script y la base `TiendaProyecto`. Si tu instancia de SQL Server es distinta, ajusta el valor de `server`.
4. **Instalar las dependencias:**
   ```bash
   npm install
   ```
   Si faltara alguna: `npm install express mssql cors jsonwebtoken`
5. **Iniciar la API:**
   ```bash
   node server_tienda.js
   ```
   Debe mostrar `API corriendo en http://localhost:5000`.
6. **Abrir la aplicación:** abre `login.html` en el navegador (doble clic o con Live Server).

### Usuarios de prueba

| Correo | Contraseña |
|---|---|
| ana@correo.com | ana1234 |
| luis@correo.com | luis1234 |

## Estructura del proyecto

```
tienda-deportiva/
├── database/
│   └── TiendaProyecto.sql     # Script completo de la base de datos
├── login.html                 # Inicio de sesión
├── pagina_principal.html      # Dashboard
├── clientes.html              # CRUD de clientes
├── productos.html             # CRUD de productos
├── pedidos.html               # Pedidos (carrito, detalle y estatus)
├── grafica_tienda.html        # Gráfica de pedidos por cliente
├── server_tienda.js           # API REST (Express + SQL Server)
├── package.json
└── README.md
```

## Endpoints principales de la API

| Método | Ruta | Descripción |
|---|---|---|
| POST | `/login` | Inicia sesión y devuelve el token |
| GET, POST | `/clientes` | Lista o crea clientes |
| GET, PUT, DELETE | `/clientes/:id` | Consulta, edita o elimina un cliente |
| GET | `/categorias`, `/marcas` | Catálogos para las listas desplegables |
| GET, POST | `/productos` | Lista o crea productos |
| GET, PUT, DELETE | `/productos/:id` | Consulta, edita o elimina un producto |
| GET, POST | `/pedidos` | Lista pedidos o crea uno completo (cliente + productos) |
| GET, PUT, DELETE | `/pedidos/:id` | Consulta, edita o elimina un pedido |
| GET | `/pedidos/:id/detalle` | Productos de un pedido |
| PUT | `/pedidos/:id/estatus` | Cambia el estatus de un pedido |
| GET | `/estadisticas/pedidos?estatus=` | Pedidos por cliente, con filtro opcional |
| GET | `/estadisticas/mas-vendidos` | Producto, categoría y marca más vendidos |

## Notas

- Las credenciales incluidas en el código son de un entorno local de práctica. En un proyecto real nunca se suben contraseñas al repositorio.
- Mejora pendiente: el token JWT se genera en el login, pero las rutas de la API todavía no lo exigen.
- Este proyecto fue asistido por por la IA Claude (Antrophic 2026), para verificaciones, aclaraciones, explicaciones y comentarios dentro del código.
