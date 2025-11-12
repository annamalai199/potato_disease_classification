# 🥔 Potato Disease Classification App

## 🌿 Overview
The **Potato Disease Classification App** is an AI-powered mobile application built with **Flutter** (frontend) and **FastAPI** (backend) to help detect potato leaf diseases from photos and videos.  
It combines **a locally trained CNN model** (for photos) with the **Roboflow API** (for video frames) to deliver accurate, real-time predictions.

This project aims to assist farmers and researchers in identifying common potato plant diseases early, reducing crop losses and improving productivity.

---

## 🧠 Key Features
✅ **Photo-based Disease Detection** using a custom-trained CNN model (FastAPI)  
✅ **Video Frame Detection** powered by the Roboflow model  
✅ **Firebase Authentication** for secure login and signup  
✅ **Image Upload & Result History** stored in Firebase  
✅ **Real-time Feedback** with confidence scores  
✅ **Clean, Modern Flutter UI**  

---

## 🏗️ Tech Stack

### 🖥️ Backend (FastAPI)
- **Framework:** FastAPI  
- **Language:** Python 3.10+  
- **Libraries:** `fastapi`, `pydantic`, `uvicorn`, `tensorflow`, `numpy`, `opencv-python`, `requests`  
- **Trained Model:** Custom CNN model for potato disease (saved locally)  
- **Video Analysis:** Roboflow API Integration  

### 📱 Frontend (Flutter)
- **Framework:** Flutter 3.x  
- **Language:** Dart  
- **Firebase:** Auth, Firestore, Storage  
- **UI:** Material Design 3  

---

## 🧩 Project Structure

potatovalid12/
├── android/ # Android native code
├── assets/ # App images, icons
├── fastapi/ # FastAPI backend folder
│ ├── main.py # FastAPI entry point
│ ├── model/ # Saved ML model (.h5 or .pt)
│ ├── requirements.txt # Dependencies for FastAPI backend
│ └── utils/ # Helper files for preprocessing
├── ios/ # iOS project files
├── lib/ # Flutter source code
│ ├── main.dart # Flutter entry point
│ ├── screens/ # Login, Signup, Home, Upload pages
│ ├── services/ # API calls, Firebase connections
│ └── widgets/ # Reusable UI components
├── pubspec.yaml # Flutter dependencies
├── firebase.json # Firebase setup
├── README.md # Documentation
