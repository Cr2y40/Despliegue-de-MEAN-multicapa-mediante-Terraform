# Despliegue de MEAN multicapa mediante Terraform

Este repositorio contiene una solución de Infraestructura como Código (IaC) para desplegar una arquitectura web multicapa automatizada en Amazon Web Services (AWS). El diseño está optimizado para soportar aplicaciones que utilicen el Stack MEAN (MongoDB, Express, Angular, Node.js).

## 📊 Arquitectura del Sistema
La infraestructura perimetral se distribuye de forma aislada e independiente en capas de seguridad:
* **Capa de Red (VPC):** Subnets públicas para balanceo y privadas para cómputo y datos.
* **Capa de Seguridad:** Grupos de seguridad (Security Groups) parametrizados con políticas de mínimo privilegio.
* **Capa de Cómputo:** Instancias EC2 para la aplicación de Node.js y la base de datos de MongoDB.
* **Capa de Balanceo (ALB):** Application Load Balancer perimetral para la distribución de tráfico HTTP (Puerto 80).

## 📂 Estructura del Proyecto
```text
Proyecto-MEAN/
│
├── main.tf
├── outputs.tf
├── variables.tf
│
├── modules/
│   ├── alb/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── compute/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── security/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   └── vpc/
│       ├── main.tf
│       ├── outputs.tf
│       └── variables.tf
│
└── README.md
