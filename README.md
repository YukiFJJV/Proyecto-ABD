# Consideraciones del proyecto

## Nota sobre la configuración de red y el entorno de ejecución

El sistema fue desarrollado y verificado en el equipo del autor. La arquitectura se compone de cuatro bases de datos: tres transaccionales (Oracle, PostgreSQL con Citus y MongoDB) y el Data Warehouse en Oracle, que funciona dentro de una máquina virtual de VMware.

Los procesos ETL del Data Warehouse extraen la información de las bases transaccionales mediante enlaces de bases de datos (DB Links). Estos enlaces apuntan a la dirección IP del equipo anfitrión dentro de la red virtual de VMware (192.168.247.1) y a los puertos de cada servicio. Por esta razón, la extracción de datos solo funciona en el equipo donde están instaladas y en ejecución las bases de origen.

### Power BI
Si el Data Warehouse se traslada a otro equipo, conservará los datos ya cargados y los reportes de Power BI seguirán funcionando, porque el archivo .pbix incluye los datos importados. Para volver a ejecutar los procesos ETL será necesario restaurar las bases de origen en el nuevo equipo y actualizar la dirección IP y los puertos de los DB Links.

## Diagrama de MongoDB
El diagrama usa como base las colecciones en `./MongoDB/Colecciones/Ejemplos` para enseñar graficamente el flujo funcional de la base de datos.

## El compañero sí trabajó pero tuvo problemas con los branches
Las asignaciones que realizó Elvin están en el Issues, ahí se puede filtrar y ver qué tenía asignado él. Por los problemas que tuvo tuve que realizar los pushes desde mi cuenta, pero algunas son sus asignaciones.

No nos repruebe inge, le echamos ganas al proyecto :C
