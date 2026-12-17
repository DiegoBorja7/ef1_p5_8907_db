# Despliegue Web Automatizado y Balanceado en AWS con Terraform

![AWS](https://img.shields.io/badge/AWS-EC2%20%7C%20ALB%20%7C%20VPC-FF9900?logo=amazonwebservices&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?logo=terraform&logoColor=white)
![OS](https://img.shields.io/badge/Amazon_Linux-2023-232F3E?logo=linux&logoColor=white)
![Apache](https://img.shields.io/badge/Apache-httpd-D22128?logo=apache&logoColor=white)
![Calificación](https://img.shields.io/badge/Calificaci%C3%B3n-20%2F20-10B981)

Repositorio correspondiente a la **Evaluación Sumativa Final 1** de la asignatura **Computación Grid y Cloud** en la **Universidad Central del Ecuador (UCE)**.

- **Autor:** Diego Borja
- **Facultad:** Ingeniería y Ciencias Aplicadas — Carrera de Computación
- **Fecha:** 10 de diciembre de 2026

---

## Descripción del Reto

El objetivo del proyecto consiste en aprovisionar de forma **100% automatizada mediante Terraform** (en un único archivo [`main.tf`](./main.tf) y sin intervención manual en los servidores) una infraestructura de alta disponibilidad en **AWS (`us-east-1`)** capaz de desplegar la aplicación web estática almacenada en [`edison-89/app-web-cloud`](https://github.com/edison-89/app-web-cloud.git) sobre **tres instancias EC2** distribuidas detrás de un **Application Load Balancer (ALB)** con monitoreo de salud personalizado en `/health.html`.

---

## Arquitectura Desplegada

```mermaid
flowchart LR
    U["Usuarios (Internet)"] -->|"HTTP :80"| ALB["Application Load Balancer (SG-ELB)"]
    ALB --> L["Listener (HTTP :80)"]
    L --> TG["Target Group (Round Robin | /health.html)"]
    TG -->|"HTTP :80 (Solo desde SG-ELB)"| EC2_1["EC2-1 (Amazon Linux 2023)"]
    TG -->|"HTTP :80 (Solo desde SG-ELB)"| EC2_2["EC2-2 (Amazon Linux 2023)"]
    TG -->|"HTTP :80 (Solo desde SG-ELB)"| EC2_3["EC2-3 (Amazon Linux 2023)"]
    GH["GitHub (edison-89/app-web-cloud)"] -.->|"git clone vía user_data"| EC2_1
    GH -.->|"git clone vía user_data"| EC2_2
    GH -.->|"git clone vía user_data"| EC2_3
```

---

## Requerimientos Técnicos Implementados

1. **Infraestructura como Código unificada (`main.tf`):**
   Toda la topología (grupos de seguridad, reglas de red, balanceador, *target group*, *listener*, asociaciones e instancias) está declarada en un único archivo [`main.tf`](./main.tf).

2. **Clúster de 3 servidores EC2 en un solo bloque:**
   Se aprovisionan **3 instancias `t2.micro`** con **Amazon Linux 2023** (`ami-0c230065b91270bc6`) utilizando un único recurso `aws_instance` mediante el meta-argumento `count = 3`.

3. **Seguridad por capas (Security Groups independientes):**
   - **`mi-security-group-elb` (ALB):** Permite tráfico de entrada `HTTP (TCP 80)` desde Internet (`0.0.0.0/0`) y restringe la salida `HTTP (TCP 80)` exclusivamente hacia el Security Group de las instancias EC2.
   - **`mi-security-group-instancias` (EC2):** Bloquea el acceso HTTP directo desde Internet aceptando peticiones `TCP 80` **únicamente desde el Security Group del ALB** (`referenced_security_group_id`), y habilita salida hacia Internet para la instalación de paquetes y clonación desde GitHub.

4. **Aprovisionamiento desatendido con `user_data`:**
   Al arrancar cada instancia EC2, el script `user_data` ejecuta automáticamente:
   - Instalación de **Apache (`httpd`)** y **Git (`git`)** mediante `dnf`.
   - Clonación del repositorio [`https://github.com/edison-89/app-web-cloud.git`](https://github.com/edison-89/app-web-cloud.git) en `/tmp/aplicacion` y publicación en `/var/www/html/`.
   - Inyección dinámica del nombre de host real de cada servidor en la barra superior del sitio (`sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html`) para identificar qué nodo responde cada petición.
   - Habilitación e inicio del servicio `httpd` (`systemctl enable` / `systemctl start`).

5. **Health Check personalizado (`/health.html`):**
   - El archivo `/var/www/html/health.html` con contenido `OK` se genera desde `user_data` **únicamente después de verificar el despliegue exitoso** de `index.html` (`set -e` y comprobación `-f /var/www/html/index.html`).
   - El `aws_lb_target_group` valida periódicamente `HTTP :80` en la ruta `/health.html` esperando código `200`, manteniendo las 3 instancias en estado **`Healthy`** y balanceando con algoritmo **`round_robin`**.

---

## Resultados y Evidencias de Funcionamiento

| Ruta del ALB | Resultado Esperado | Estado Obtenido |
| :--- | :--- | :--- |
| `/` | Aplicación web del repositorio mostrando el hostname de cada instancia EC2 | Balanceo *Round Robin* verificado en las 3 instancias |
| `/health.html` | Texto `OK` y código de estado `HTTP 200` | `OK` (`HTTP 200`) — 3/3 instancias `Healthy` |

### 1. Distribución de peticiones entre los 3 servidores EC2 ( vía DNS del ALB )

#### Servidor EC2 #1 (`ip-172-31-21-137.ec2.internal`)
![Balanceo en EC2 1](./docs/img/evidencia-balanceo-ec2-1.jpg)

#### Servidor EC2 #2 (`ip-172-31-23-165.ec2.internal`)
![Balanceo en EC2 2](./docs/img/evidencia-balanceo-ec2-2.jpg)

#### Servidor EC2 #3 (`ip-172-31-22-120.ec2.internal`)
![Balanceo en EC2 3](./docs/img/evidencia-balanceo-ec2-3.jpg)

### 2. Verificación del Health Check personalizado (`/health.html`)
![Health Check OK](./docs/img/evidencia-health-check.png)

---

## Estructura del Repositorio

```text
ef1_p5_8907_db/
├── main.tf                                                # Infraestructura completa en AWS con Terraform
├── .gitignore                                             # Exclusión de binarios .terraform/ y archivos .tfstate
├── .terraform.lock.hcl                                    # Bloqueo de versión del proveedor hashicorp/aws
├── LICENSE                                                # Licencia del repositorio
├── README.md                                              # Documentación del proyecto y evidencias
└── docs/
    ├── EvaluacionFinal1_Terraform_Cloud_Actualizada.pdf   # Enunciado oficial y rúbrica de la evaluación
    ├── EVALUACIÓN SUMATIVA FINAL I - BORJA DIEGO.pdf      # Informe de evidencias entregado
    └── img/                                               # Capturas extraídas del despliegue en AWS
        ├── evidencia-balanceo-ec2-1.jpg
        ├── evidencia-balanceo-ec2-2.jpg
        ├── evidencia-balanceo-ec2-3.jpg
        └── evidencia-health-check.png
```

### Documentos en `docs/`
- [Enunciado y rúbrica de la evaluación (PDF)](./docs/EvaluacionFinal1_Terraform_Cloud_Actualizada.pdf)
- [Informe de entrega con capturas — Diego Borja (PDF)](./docs/EVALUACIÓN%20SUMATIVA%20FINAL%20I%20-%20BORJA%20DIEGO.pdf)

---

## Instrucciones de Despliegue

### Prerrequisitos
- [Terraform](https://developer.hashicorp.com/terraform/install) instalado.
- Credenciales de AWS CLI configuradas para la región `us-east-1`.

### Comandos

```bash
# 1. Inicializar el directorio de trabajo y descargar el provider de AWS
terraform init

# 2. Validar la sintaxis de la configuración
terraform validate

# 3. Previsualizar el plan de ejecución
terraform plan

# 4. Aprovisionar la infraestructura en AWS
terraform apply -auto-approve

# 5. Eliminar los recursos al finalizar las pruebas para evitar cargos
terraform destroy -auto-approve
```
