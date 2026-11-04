<?php
// Parte 5 - Ivan: muestra la tabla Productos de PostgreSQL.
// Los datos de conexión llegan como variables de entorno (docker-compose.yml, servicio php)
$host    = getenv('DB_HOST');
$puerto  = getenv('DB_PORT') ?: '5432';
$base    = getenv('DB_NAME');
$usuario = getenv('DB_USER');
$clave   = getenv('DB_PASSWORD');

try {
    $conexion = new PDO("pgsql:host=$host;port=$puerto;dbname=$base", $usuario, $clave,
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
    $productos = $conexion->query('SELECT idProducto, nombre, descripcion, tipo FROM Productos ORDER BY idProducto')
                          ->fetchAll(PDO::FETCH_ASSOC);
} catch (PDOException $e) {
    // Solo el mensaje: la traza completa podría enseñar la contraseña
    $error = $e->getMessage();
}
?>
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <title>Productos - Ivan Gastineau Laine</title>
</head>
<body style="font-family: sans-serif;">
  <h1>Ivan Gastineau Laine</h1>
  <h2>Tabla Productos (base de datos <?= htmlspecialchars($base) ?>)</h2>
<?php if (isset($error)): ?>
  <p style="color: #b00000;">No se ha podido leer la tabla: <?= htmlspecialchars($error) ?></p>
<?php else: ?>
  <table border="1" cellpadding="6" style="border-collapse: collapse;">
    <tr><th>idProducto</th><th>nombre</th><th>descripcion</th><th>tipo</th></tr>
<?php foreach ($productos as $producto): ?>
    <tr>
      <?php // PostgreSQL pasa a minúsculas los nombres sin comillas: idProducto es idproducto ?>
      <td><?= htmlspecialchars($producto['idproducto']) ?></td>
      <td><?= htmlspecialchars($producto['nombre']) ?></td>
      <td><?= htmlspecialchars($producto['descripcion']) ?></td>
      <td><?= htmlspecialchars($producto['tipo']) ?></td>
    </tr>
<?php endforeach; ?>
  </table>
<?php endif; ?>
  <p>Página generada por PHP <?= PHP_VERSION ?> en el contenedor php, a través de Apache.</p>
</body>
</html>
