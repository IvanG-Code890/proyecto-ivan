-- Parte 5 - Ivan: el script del profesor (enunciado, apartado Kubernetes), con la base ivan en lugar de sergio.
-- PostgreSQL lo ejecuta una sola vez: la primera, con $HOME/datos-postgressql vacía.
ALTER ROLE root WITH LOGIN PASSWORD 'clave1';
GRANT ALL PRIVILEGES ON DATABASE ivan TO root;
CREATE TABLE Productos(
  idProducto serial PRIMARY KEY,
  nombre varchar(50) NOT NULL,
  descripcion varchar(500) NOT NULL,
  tipo varchar(50) NOT NULL
) ;
INSERT INTO Productos (idProducto, nombre, descripcion, tipo) VALUES
(1, 'MacBook Pro', 'Portátil ligero con sistema operativo macOS', 'Portatil'),
(2, 'Samsung Pixel 10','Movil de alta gama', 'Smartphone');
