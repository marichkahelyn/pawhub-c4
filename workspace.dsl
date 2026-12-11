workspace "PawHub" "Модель C4 вебсистеми притулку тварин і волонтерів PawHub (ЛР № 8)" {

    !impliedRelationships false

    model {
        // Особи - основні актори ЛР № 6
        visitor = person "Відвідувач" "Неавтентифікована особа: реєструється, дивиться каталог і публічний звіт"
        adopter = person "Усиновлювач" "Обирає тварину й подає заявку на усиновлення"
        volunteer = person "Волонтер" "Записується на волонтерські зміни"
        donor = person "Донор" "Жертвує кошти й дивиться публічний звіт; реєстрація не обов'язкова"
        admin = person "Адміністратор" "Працівник притулку: створює картки й зміни, розглядає заявки на усиновлення"
        vet = person "Ветеринар" "Працівник притулку: веде медичний облік і змінює статус тварини"

        // Зовнішні системи - другорядні актори ЛР № 6
        gateway = softwareSystem "Платіжний шлюз" "Проводить онлайн-платіж і повертає результат" "External"
        notify = softwareSystem "Сервіс сповіщень" "Доставляє усиновлювачу повідомлення про рішення за заявкою (e-mail, Telegram)" "External"

        pawhub = softwareSystem "PawHub" "Облік тварин притулку, усиновлення, волонтерські зміни, пожертви й публічна звітність" {

            web = container "Веб-застосунок" "Інтерфейс для всіх ролей: каталог, заявки, зміни, пожертви, звіт" "TypeScript, React (SPA)" "Browser"

            api = container "PawHub API" "Логіка прецедентів, автентифікація й перевірка ролей, доступ до даних, виклики зовнішніх систем" "Java 21, Spring Boot 3" {
                group "Вхідні адаптери (REST)" {
                    authFilter = component "Фільтр автентифікації й ролей" "Перевіряє токен доступу й роль користувача (UC-02, QR-03)" "Spring Security, JWT, bcrypt"
                    donationCtl = component "REST-контролер пожертв" "Приймає запит на пожертву від форми (UC-15)" "Spring MVC, @RestController"
                    applicationCtl = component "REST-контролер заявок" "Приймає запити на розгляд заявки й рішення (UC-10, UC-11)" "Spring MVC, @RestController"
                }
                group "Застосунок і домен" {
                    donationSvc = component "Сервіс пожертв" "Керує сценарієм пожертви: створює пожертву, веде її статус (UC-15)" "Spring @Service"
                    decisionSvc = component "Сервіс рішень за заявками" "Керує схваленням і відхиленням заявки, змінює статус тварини (UC-11)" "Spring @Service"
                    domainModel = component "Доменна модель" "Сутності й правила: Пожертва, ЗаявкаНаУсиновлення, Тварина, Користувач" "Java-класи"
                }
                group "Вихідні адаптери" {
                    repos = component "Репозиторії MySQL" "Реалізують ІРепозиторійПожертв, ІРепозиторійЗаявок і ІРепозиторійТварин (патерн Repository)" "Spring Data JPA"
                    paymentAdapter = component "Адаптер платіжного шлюзу" "Реалізує ІПлатіжнийСервіс і передає виклики шлюзу (патерн Adapter)" "Spring RestClient"
                    notifyAdapter = component "Адаптер сервісу сповіщень" "Реалізує ІСповіщення: публікує подію рішення в чергу (патерн Adapter)" "Spring Data Redis"
                }
            }

            db = container "База даних pawhub" "11 таблиць ЛР № 4: користувачі, тварини, ветеринарні події, заявки, зміни, пожертви, витрати" "MySQL 8" "Database"
            queue = container "Черга сповіщень" "Події рішень за заявками, що чекають на доставку" "Redis Streams" "Queue"
            worker = container "Обробник сповіщень" "Бере події з черги й доставляє повідомлення з повторними спробами" "Java 21 (фоновий процес)"
        }

        // Рівень 1 - системний контекст (без технологій)
        visitor -> pawhub "Реєструється, дивиться каталог тварин і публічний звіт"
        adopter -> pawhub "Обирає тварину й подає заявку на усиновлення"
        volunteer -> pawhub "Записується на волонтерські зміни"
        donor -> pawhub "Робить пожертву й дивиться публічний звіт"
        admin -> pawhub "Веде картки тварин, розглядає заявки, створює зміни"
        vet -> pawhub "Веде медичний облік і змінює статус тварини"
        pawhub -> gateway "Передає суму пожертви й отримує результат платежу"
        pawhub -> notify "Передає повідомлення про рішення за заявкою"
        notify -> adopter "Доставляє повідомлення про рішення"

        // Рівень 2 - контейнери
        visitor -> web "Реєструється, дивиться каталог і звіт" "HTTPS"
        adopter -> web "Обирає тварину й подає заявку" "HTTPS"
        volunteer -> web "Записується на зміни" "HTTPS"
        donor -> web "Робить пожертву" "HTTPS"
        admin -> web "Веде тварин, заявки й зміни" "HTTPS"
        vet -> web "Веде медичний облік" "HTTPS"
        web -> api "Викликає API з токеном доступу" "JSON/HTTPS"
        api -> db "Читає й записує дані" "SQL/TCP (JDBC)"
        api -> gateway "Передає суму платежу й отримує результат; реквізити карток обробляє лише шлюз" "JSON/HTTPS"
        api -> queue "Публікує події рішень за заявками" "Redis" "Async"
        worker -> queue "Отримує події рішень" "Redis" "Async"
        worker -> notify "Надсилає листи й повідомлення" "SMTP/TLS, HTTPS (Telegram Bot API)"

        // Рівень 3 - компоненти PawHub API
        web -> authFilter "Надсилає запити з токеном доступу" "JSON/HTTPS"
        authFilter -> donationCtl "Передає перевірений запит донора"
        authFilter -> applicationCtl "Передає перевірений запит адміністратора"
        donationCtl -> donationSvc "Викликає сценарій пожертви"
        applicationCtl -> decisionSvc "Викликає сценарій рішення"
        donationSvc -> domainModel "Створює й підтверджує пожертву"
        decisionSvc -> domainModel "Схвалює або відхиляє заявку, змінює статус тварини"
        donationSvc -> repos "Зберігає пожертву"
        decisionSvc -> repos "Знаходить і зберігає заявку й тварину"
        donationSvc -> paymentAdapter "Просить провести платіж"
        decisionSvc -> notifyAdapter "Передає сповіщення про рішення" "" "Async"
        repos -> db "Читає й записує дані" "SQL/TCP (JDBC)"
        paymentAdapter -> gateway "Передає суму платежу й отримує результат" "JSON/HTTPS"
        notifyAdapter -> queue "Публікує подію рішення" "Redis" "Async"

        // Розгортання
        prod = deploymentEnvironment "Production" {
            deploymentNode "Пристрій користувача" "" "ПК або смартфон, веб-браузер" {
                webInst = containerInstance web
            }
            deploymentNode "Сервер застосунків" "" "Ubuntu Server 24.04 LTS, Docker Engine" {
                proxy = infrastructureNode "Зворотний проксі" "TLS, роздача статичних файлів SPA, маршрутизація /api" "nginx"
                apiInst = containerInstance api
                queueInst = containerInstance queue
                workerInst = containerInstance worker
            }
            deploymentNode "Сервер бази даних" "" "Ubuntu Server 24.04 LTS" {
                deploymentNode "СКБД" "" "MySQL 8 Community Server" {
                    dbInst = containerInstance db
                }
                backupJob = infrastructureNode "Резервне копіювання" "Щодобова копія бази, зберігання не менше 30 днів (QR-07)" "cron, mysqldump"
            }
            deploymentNode "Окреме сховище копій" "" "Файлове сховище на іншому сервері" {
                backupStore = infrastructureNode "Сховище резервних копій" "Копії за останні 30 днів" "SFTP"
            }
            webInst -> proxy "Завантажує SPA й надсилає запити до API" "HTTPS, порт 443"
            proxy -> apiInst "Передає запити до API" "HTTP, порт 8080"
            backupJob -> dbInst "Створює щодобову копію" "SQL/TCP"
            backupJob -> backupStore "Передає копії на зберігання" "SFTP"
        }
    }

    views {
        systemContext pawhub "Context" "Діаграма системного контексту PawHub" {
            include *
            autoLayout lr
        }

        container pawhub "Containers" "Діаграма контейнерів PawHub" {
            include *
            // зв'язок показано на діаграмі контексту
            exclude relationship==notify->adopter
            autoLayout tb
        }

        component api "Components" "Діаграма компонентів контейнера PawHub API" {
            include *
            autoLayout tb
        }

        dynamic pawhub "UC11" "Динамічна діаграма UC-11 «Ухвалити рішення за заявкою»" {
            admin -> web "Обирає рішення за заявкою: схвалити або відхилити"
            web -> api "Надсилає рішення з токеном доступу"
            api -> db "Читає заявку й перевіряє, що її статус «нова»"
            api -> db "Зберігає рішення, виконавця й час; за схвалення змінює статус тварини"
            api -> queue "Публікує подію рішення"
            worker -> queue "Отримує подію"
            worker -> notify "Надсилає повідомлення усиновлювачу"
            notify -> adopter "Доставляє повідомлення про рішення"
            autoLayout lr
        }

        deployment pawhub prod "Deployment" "Діаграма розгортання, середовище Production" {
            include *
            // запити від браузера проходять через зворотний проксі
            exclude relationship==webInst->apiInst
            autoLayout tb
        }

        styles {
            element "Element" {
                color #ffffff
            }
            element "Person" {
                shape Person
                background #08427b
            }
            element "Software System" {
                background #438dd5
            }
            element "External" {
                background #8b8b8b
            }
            element "Container" {
                background #438dd5
            }
            element "Browser" {
                shape WebBrowser
            }
            element "Database" {
                shape Cylinder
            }
            element "Queue" {
                shape Pipe
            }
            element "Component" {
                background #b7d6f4
                color #000000
            }
            element "Deployment Node" {
                color #000000
            }
            element "Infrastructure Node" {
                background #e5e5e5
                color #000000
            }
            relationship "Relationship" {
                style dashed
            }
            relationship "Async" {
                style dotted
            }
        }
    }
}
