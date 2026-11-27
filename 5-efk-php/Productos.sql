-- Parte 5 - Ivan: el script del ejemplo del profesor (ejemploPHPNginxPostgres), sin cambios. Crea la tabla
-- que lee index.php, con la columna foto (foto1.png y foto2.png están en app/). La base es "ivan" (POSTGRES_DB).
-- PostgreSQL lo ejecuta una sola vez: la primera, con $HOME/datos-postgressql vacía.
CREATE TABLE Productos(
  idProducto serial PRIMARY KEY,
  nombre varchar(100) NOT NULL,
  descripcion varchar(500) NOT NULL,
  foto varchar(100) NOT NULL
) ;
INSERT INTO Productos (idProducto, nombre, descripcion, foto) VALUES
(1, 'Ordenador ASUS', 'Portátil ligero y muy recomendable', 'foto1.png'),
(2, 'Ordenador MSI', 'Portatil alta gama', 'foto2.png');
