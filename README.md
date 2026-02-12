# 🌱 EcoBite

**Smart Queue Management & Surplus-Aware Food Ordering System**

EcoBite is a production-oriented, role-based mobile application built with **Flutter** and **Firebase Cloud Firestore**, designed to optimise campus food stall operations through structured queue control, real-time pricing synchronisation, and automated surplus management.

The system introduces enforceable queue fairness, waste-reduction automation, and a sustainable subscription model — all while maintaining real-time consistency across distributed clients.

---

## 🚀 Core Architecture

### Frontend

* **Flutter (Dart)**
* Role-based navigation (Customer / Vendor / Admin)
* Stateful + real-time Firestore stream integration
* Live UI updates for pricing and order states

### Backend

* **Firebase Cloud Firestore**
* Real-time listeners for:

  * Order state transitions
  * Surplus pricing toggles
  * Queue enforcement logic
* Structured collections with nested subcollections

### Cloud Integrations

* **Cloudinary** – Image storage & CDN delivery
* **Hugging Face Inference API** – AI text-to-image generation
* Firebase Authentication – Secure login & role separation

---

## 🏗 System Design Principles

* **Vendor-controlled preparation flow**
* **Strict queue enforcement (no priority bypass)**
* **Real-time cart recalculation**
* **Surplus automation tied to operational constraints**
* **Clear separation of roles and permissions**
* **Financial sustainability without increasing food prices**

---

## 🔥 Key Features

### 1️⃣ Fast Queue Subscription (Enforced Priority Logic)

A premium subscription unlocks priority queue placement.

**Queue Enforcement Rules:**

* Fast Queue orders must be processed before Normal Queue
* Vendors cannot start Normal orders while Fast orders exist
* UI-level and logic-level blocking prevents bypass

This guarantees fairness while generating recurring admin revenue.

---

### 2️⃣ Automated Surplus Discount Engine

Time-based surplus activation designed to reduce food waste.

**Behaviour Logic:**

* Auto-enable at configured `surplusStartTime`
* Manual override supported
* Auto-disable after `lastOrderCutoffMins`
* Prevents discounted orders from spilling into next operating day

This integrates directly with:

* Stall operating hours
* Order cutoff enforcement
* Real-time menu pricing

---

### 3️⃣ Live Menu & Cart Price Synchronisation

Cart totals are dynamically recomputed using Firestore listeners.

If surplus pricing changes while a customer is browsing:

* UI updates instantly
* Totals recalculate automatically
* Prevents stale pricing or incorrect billing

This ensures **strong pricing consistency across distributed sessions**.

---

### 4️⃣ Structured Order Lifecycle

```
Queued → Preparing → Ready → Collected
```

* 6-digit secure pickup verification
* Timestamp tracking
* Separation of Fast vs Normal queue
* Completed order archive

---

### 5️⃣ Preference System (Per-Item Customisation)

* Vendors define `preferenceOptions[]` per menu item
* Customers select preferences per cart line
* Preferences stored inside order `items[]`
* Visible during preparation

---

### 6️⃣ Halal Certification Workflow

* Vendor submits request
* Admin approval system
* Status visibility:

  * Not Requested
  * Pending
  * Approved

Implements lightweight compliance workflow within Firestore.

---

### 7️⃣ AI Menu Image Management

* Upload vendor images
* Generate via Hugging Face API
* Preview before saving
* Secure CDN delivery via Cloudinary

No local GPU or model hosting required.

---

## 📊 Firestore Data Model (Simplified)

### `stalls`

```
stallId
name
location
openTime
closeTime
isOpen
lastOrderCutoffMins
halalRequested
halalApproved
```

### `stalls/{stallId}/menuItems`

```
itemId
name
price
prepMins
isAvailable
surplusPrice
surplusStartTime
isSurplusEnabled
isVegetarian
preferenceOptions[]
imageUrl
imageSource
```

### `orders`

```
orderId
customerId
stallId
items[]
status
pickupCode
isFastQueue
timestamps
```

### `subscriptionTransactions`

```
userId
planType
amount
timestamp
discountApplied
```

---

## 💡 Business & Sustainability Model

* Fast Queue subscriptions generate recurring revenue
* New user discounts subsidised by admin (vendor earnings unaffected)
* Surplus system reduces food waste without manual tracking
* Admin dashboard tracks:

  * Revenue
  * Active stalls
  * Subscription metrics

---

## 🔐 Role-Based Access Control

| Role     | Permissions                                    |
| -------- | ---------------------------------------------- |
| Customer | Browse, order, subscribe, track                |
| Vendor   | Manage orders, update status, control surplus  |
| Admin    | Manage stalls, vendors, revenue, certification |

Access logic enforced at:

* Authentication layer
* Navigation routing
* Firestore security rules

---

## 🌍 Impact

### Operational

* Structured preparation workflow
* Reduced queue chaos
* Accurate wait-time expectation

### Financial

* Subscription revenue without raising food prices
* Controlled premium queue access

### Sustainability

* Incentivised late purchases
* Automated surplus discounting
* Reduced food waste

---

## 📈 Why This Project Stands Out

* Enforced priority queue logic (not just UI sorting)
* Real-time distributed pricing consistency
* Time-aware surplus automation integrated with stall operations
* Full multi-role architecture
* Cloud-integrated AI image pipeline
* Sustainable monetisation strategy

---

## 🧪 Future Improvements

* Estimated wait-time prediction model
* Analytics dashboard for vendors
* Demand forecasting
* Push notifications
* Payment gateway integration

---

## 📦 Tech Stack Summary

* Flutter (Dart)
* Firebase Authentication
* Cloud Firestore
* Cloudinary
* Hugging Face Inference API

---

## 📌 Project Context

Developed for **Mobile Applications Development (MAD)**
Platform: Flutter
Backend: Cloud Firestore

---

# EcoBite

**Smart Ordering. Fair Queues. Less Waste.**

---
