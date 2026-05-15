# BIS-HUB (Al-Azhar BIS App) 🚀

An integrated application dedicated to Business Information Systems (BIS) students at Al-Azhar University, aiming to facilitate access to study resources, schedules, and student interaction.

---

## 📸 Screenshots

| Home Screen | Study Resources | Student Forum |
| :---: | :---: | :---: |
| ![Screen 1](assets/screenshots/screen1.png) | ![Screen 2](assets/screenshots/screen2.png) | ![Screen 3](assets/screenshots/screen3.png) |

| Admin Dashboard | Schedules | Profile Settings |
| :---: | :---: | :---: |
| ![Screen 4](assets/screenshots/screen4.png) | ![Screen 5](assets/screenshots/screen5.png) | ![Screen 6](assets/screenshots/screen6.png) |

> [!TIP]
> **How to add your own screenshots:**
> 1. Create a folder named `screenshots` inside the `assets` directory.
> 2. Add your images there (e.g., `screen1.png`, `screen2.png`, etc.).
> 3. GitHub will automatically render them in the table above.

---

## 📱 App Features

### 1. Student Application (Flutter)
- **Study Schedules**: View schedules based on year, group, and faculty.
- **Study Resources**: Dedicated section for course materials and files (Drive Links).
- **Notes Market**: Ability to order study notes and track orders.
- **Forum**: A Reddit-like system for interaction, asking questions, and commenting.
- **Notifications**: Receive instant notifications (SSE) and important announcements.
- **Profile**: Manage personal data, avatar, and privacy settings.

### 2. Admin Dashboard (React Admin)
- **Statistics**: General overview of app usage (users, posts, orders).
- **Management**: Full control over users, schedules, and materials.
- **Data Export**: Export notes orders to Excel files for offline processing.
- **Broadcast**: Send custom notifications or popups to all users.

### 3. Backend (FastAPI)
- **High Performance**: Built with FastAPI for speed and reliability.
- **Auth**: JWT-based authentication with Firebase support.
- **Database**: PostgreSQL/SQLite integration with SQLAlchemy.
- **Cloud Storage**: Supabase integration for image and file storage.

## 🛠 Tech Stack

- **Frontend (Mobile/Web)**: Flutter
- **Backend**: Python (FastAPI, SQLAlchemy)
- **Admin Dashboard**: React (Vite, Tailwind CSS, ShadcnUI)
- **Database**: PostgreSQL / SQLite
- **Storage**: Supabase
- **Authentication**: JWT, Firebase Auth

## 📂 Project Structure

- `lib/`: Flutter application code.
- `backend/`: API and database code.
- `admin-dashboard/`: Admin panel code (React).
- `assets/`: Images and static files.

## ⚙️ Getting Started

### 1. Running the Backend
```bash
cd backend
pip install -r requirements.txt
python main.py
```
*Note: Ensure you set up a `.env` file with required variables (`SECRET_KEY`, `SUPABASE_URL`, etc).*

### 2. Running the Flutter App
```bash
flutter pub get
flutter run
```

### 3. Running the Admin Dashboard
```bash
cd admin-dashboard
npm install
npm run dev
```

## 📄 License
This project is for educational and service purposes for BIS students.
