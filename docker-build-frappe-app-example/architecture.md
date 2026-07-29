## Docker-build Architecture — পুরো ব্যাখ্যা (বাংলায়)

চলো পুরোটা বুঝি — তুমি যখন `docker compose up -d` দাও, তখন কী হয়, কোন ফাইল কী করে, সব।

---

### 📁 ফাইল ও ডিরেক্টরি স্ট্রাকচার

```
wafidesk/
├── apps/                        # লোকাল অ্যাপগুলোর সোর্স কোড
│   ├── hrms/
│   ├── wafierp_theme/
│   └── bizpata/
│
└── docker-build/                # <-- আমরা এখানে work করছি
    ├── Dockerfile               # ইমেজ বিল্ড করার রেসিপি
    ├── docker-compose.yml       # সব সার্ভিসের অর্কেস্ট্রেশন
    ├── docker-entrypoint.sh     # কন্টেইনার স্টার্ট হলে যা চালাবে
    └── apps.json                # (তালিকা)
```

---

### 🏗️ **Step 1: Dockerfile — ইমেজ বিল্ড (একবারই চলে)**

```dockerfile
FROM frappe/erpnext:v16.29.0     # বেস ইমেজ হিসেবে ERPNext v16 নিচ্ছে
USER root                         # root ইউজারে সুইচ
RUN apt-get install -y git        # git ইন্সটল করছে (bench get-app এর জন্য)
COPY apps/hrms /staged-apps/hrms  # লোকাল অ্যাপগুলো staged-apps-এ কপি
COPY apps/bizpata /staged-apps/bizpata
USER frappe                        # আবার frappe ইউজারে ফিরে
WORKDIR /home/frappe/frappe-bench
RUN bench get-app /staged-apps/hrms   # staged-apps থেকে apps ডিরেক্টরিতে install
RUN bench get-app /staged-apps/bizpata
RUN rm -rf /staged-apps               # staged-apps মুছে দিচ্ছে
RUN echo '{"socketio_port": 9000}' > sites/common_site_config.json  # vite build এর জন্য প্রয়োজন
RUN bench build                       # ফ্রন্টএন্ড অ্যাসেট বিল্ড (CSS/JS)
```

**মনে রেখো:** Dockerfile শুধু **একবার** চলে — যখন `docker build` বা `docker compose build` দেওয়া হয়। এরপর তৈরি ইমেজ (`bizpata-ecommerce:1.0.1`) রেডি।

---

### 🚀 **Step 2: docker-compose.yml — সব সার্ভিস একসাথে চালানো**

তিনটা সার্ভিস আছে:

| সার্ভিস | ইমেজ | কাজ |
|---|---|---|
| `mariadb` | `mariadb:10.6` | ডাটাবেজ (Frappe এর সব ডেটা রাখে) |
| `redis-cache` | `redis:6.2-alpine` | ক্যাশিং (দ্রুত ডেটা অ্যাক্সেস) |
| `redis-queue` | `redis:6.2-alpine` | ব্যাকগ্রাউন্ড জব কিউ |
| `app` | `bizpata-ecommerce:1.0.1` | মূল Frappe অ্যাপ |

**app সার্ভিসের বিশেষত্ব:**
```yaml
ports:
  - "8001:8000"        # হোস্টের 8001 → কন্টেইনারের 8000
volumes:
  - sites-data:/home/frappe/frappe-bench/sites  # ডেটা পার্সিস্টেন্ট রাখার জন্য
command: >
  bash -c "
    bench set-config -g redis_cache ... &&    # Redis কনফিগার
    ./docker-entrypoint.sh                    # এন্ট্রিপয়েন্ট চালায়
  "
```

---

### 🎬 **Step 3: docker-entrypoint.sh — কন্টেইনার স্টার্ট হলে যা চালায়**

এটা **প্রতিবার** চলে যখন কন্টেইনার start/restart হয়।

```
কন্টেইনার স্টার্ট
       │
       ▼
┌─────────────────────────────┐
│ DB_HOST resolvable কিনা চেক │ ← mariadb কন্টেইনার রেডি না হলে exit
└─────────────────────────────┘
       │
       ▼
┌─────────────────────────────┐
│ sites/bizpata.local/        │
│ ফোল্ডার আছে?                │ ← ভলিউমের ডেটা চেক করছে
│   ▲ NO                     │
│   └── bench new-site ...    │ ← প্রথমবার: নতুন সাইট + DB তৈরি
│   YES                      │
│   └── (skip)               │ ← পরবর্তী বার: সরাসরি চলে যাবে
└─────────────────────────────┘
       │
       ▼
┌─────────────────────────────┐
│ DB_HOST, DB_PORT সেট করছে   │ ← runtime env থেকে কনফিগ
└─────────────────────────────┘
       │
       ▼
┌─────────────────────────────┐
│ bench install-app           │
│   - erpnext                 │ ← প্রতিবার চালায় (migration/patch
│   - hrms                    │   প্রয়োগ করার জন্য)
│   - wafierp_theme           │
│   - bizpata                 │
└─────────────────────────────┘
       │
       ▼
┌─────────────────────────────┐
│ bench start                 │ ← web server + সব worker চালু
│   web: bench serve :8000    │
│   worker: bench worker      │
│   socketio: node socketio   │
│   schedule: bench schedule  │
└─────────────────────────────┘
```

---

### 🔄 **ডেটা ফ্লো — পুরো সিস্টেম কীভাবে কাজ করে**

```
তুমি (Browser)
    │
    │ http://bizpata.local:8001/
    ▼
┌─────────────────────┐
│  Docker Host        │
│  port 8001          │
└──────┬──────────────┘
       │ (port mapping)
       ▼
┌─────────────────────┐
│  app কন্টেইনার       │
│  port 8000          │
│  Frappe Web Server  │ ← bench serve
│       │             │
│       ▼             │
│  Frappe App         │ ← bizpata, hrms, erpnext
│       │             │
│       ├──► MariaDB  │ ← ডেটা পড়া/লেখা
│       ├──► Redis    │ ← ক্যাশ, ব্যাকগ্রাউন্ড জব
│       └──► Worker   │ ← async jobs (email, reports ইত্যাদি)
└─────────────────────┘
```

---

### 📌 **মূল পয়েন্টসমূহ**

1. **Dockerfile** → ইমেজ তৈরি (code + dependencies + assets build)
2. **docker-compose.yml** → সব কন্টেইনার একসাথে অর্কেস্ট্রেট
3. **docker-entrypoint.sh** → runtime initialization (DB check, site create, app install, migrations)

**ভলিউম (`sites-data`)** গুরুত্বপূর্ণ — কারণ:
- সাইটের ডেটা, DB কনফিগ, আপলোড করা ফাইল সব এখানে থাকে
- কন্টেইনার ডিলিট করলেও ডেটা যায় না
- নতুন ইমেজ দিলেও পুরনো ডেটা থাকে








docker-entrypoint.sh কিভাবে রান হয়, তা দেখি —

## 🎯 আসলে এটি রান হয় **দুটো জায়গা থেকে**

### 1️⃣ কন্টেইনার স্টার্ট হলে — `CMD` এর মাধ্যমে

Dockerfile-এর শেষ লাইন:

```dockerfile
CMD ["./docker-entrypoint.sh"]
```

`docker run` বা `docker compose up` দেওয়ার পর Docker **ডিরেক্টলি** এই command টি executes করে। কিন্তু...

### 2️⃣ কিন্তু আমাদের ক্ষেত্রে — `command` ওভাররাইড করছে

docker-compose.yml-এ দেখো:

```yaml
app:
  image: bizpata-ecommerce:1.0.1
  command: >
    bash -c "
      bench set-config -g redis_cache redis://redis-cache:6379 &&
      bench set-config -g redis_queue redis://redis-queue:6379 &&
      bench set-config -g redis_socketio redis://redis-queue:6379 &&
      ./docker-entrypoint.sh
    "
```

docker-compose.yml-এ **`command:`** দেওয়া থাকলে, সেটি Dockerfile-এর `CMD` কে **ওভাররাইড** করে।

## 📋 মানে পুরো ফ্লোটা এমন:

```
docker compose up -d
       │
       ▼
Docker app কন্টেইনার তৈরি করে
       │
       ▼
docker-compose.yml-এর "command:" টা executes করে
       │
       ▼
bash -c "
  bench set-config -g redis_cache ...   ← Redis কনফিগার
  &&  ./docker-entrypoint.sh            ← 🎯 তখনই entrypoint.sh রান হয়
"
```

## 🆚 `CMD` vs `command:` — পার্থক্য

| জায়গা | কোথায় লেখা | ওভাররাইড হয়? |
|---|---|---|
| `CMD ["./docker-entrypoint.sh"]` | Dockerfile-এ | ❌ — docker-compose.yml-এর `command:` এর জন্য ওভাররাইড হয় |
| `command: bash -c "... && docker-entrypoint.sh"` | docker-compose.yml-এ | ✅ — এটাই আসলে চলে |

**সারমর্ম:** docker-entrypoint.sh রান হয় **`bash -c` কমান্ডের শেষ স্টেপ হিসেবে**, যা ট্রিগার হয় যখন তুমি `docker compose up -d` (বা `docker compose start`) দাও।


