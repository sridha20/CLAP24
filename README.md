
# 🎬 CLAP24 — The Creative Industry Platform

### Your Talent. Your Projects. Your Industry.

CLAP24 is a digital platform designed to connect professionals across the film, entertainment, and creative industries.

It enables creative professionals to build professional identities, showcase portfolios, discover opportunities, connect with industry professionals, collaborate on projects, and establish verified records of their contributions.

**Our vision is to build a unified global professional ecosystem for the creative industry.**

---

## 🚀 Project Overview

The creative industry often relies on scattered platforms, personal networks, and informal communication to discover talent and opportunities.

CLAP24 aims to simplify this process by bringing creative professionals, projects, opportunities, and collaborations together in one ecosystem.

### 🌟 Core Features

#### 👤 Professional Profiles
- Create personalized professional profiles.
- Showcase skills, experience, and specializations.
- Add profile pictures, biographies, and professional information.
- Build a professional identity within the creative industry.

#### 🎨 Portfolio Management
- Showcase creative work and previous projects.
- Highlight professional achievements.
- Organize creative work in one place.
- Build a digital portfolio.

#### 🔍 Discover Professionals
- Explore creative professionals.
- Discover actors, directors, editors, cinematographers, and other specialists.
- Find professionals based on skills and specializations.
- Discover potential collaborators.

#### 🎥 Projects & Opportunities
- Discover ongoing and upcoming creative projects.
- Explore casting calls and crew requirements.
- Find internships and collaboration opportunities.
- Discover opportunities across different creative fields.

#### 📢 Create Projects & Opportunities
- Publish creative projects.
- Post casting requirements.
- Create crew vacancies.
- Share collaboration opportunities.

#### 🤝 Applications & Recruitment
- Apply for available opportunities.
- Manage applications.
- Review applicants for published opportunities.
- Discover suitable candidates for projects.

#### 🏆 Verified Project Credits
- Maintain records of professional contributions.
- Showcase completed projects.
- Build professional credibility.
- Establish trust through project credit verification.

#### 🔐 Trust & Safety
- Secure authentication.
- Structured professional identities.
- Verification mechanisms for project credits.
- Measures to reduce fake casting calls and fraudulent opportunities.

---

## 🔑 Demo Login Credentials

Use the following sample credentials to explore CLAP24.

| Field | Demo Credentials |
|---|---|
| Mobile Number | `+919989909090` |
| OTP | `123456` |
| Authentication | Phone Number + OTP |

### Login Instructions

1. Launch the CLAP24 application.
2. Navigate to the Login screen.
3. Select mobile number authentication.
4. Enter `+919989909090`.
5. Enter the demo OTP `123456`.
6. Complete verification and access the application.

> **Note:** These are sample demonstration credentials. The phone number and OTP must be configured in Firebase Authentication under Phone numbers for testing, or supported through a dedicated demo authentication flow. They are not guaranteed to work with regular SMS verification.

---

## 🛠️ Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform mobile development |
| Dart | Programming language |
| Firebase Authentication | User authentication |
| Cloud Firestore | Database management |
| Firebase Storage | Media and image storage |
| Google Sign-In | Google authentication |
| Git | Version control |
| GitHub | Source code management |
| VS Code | Development environment |
| Xcode | iOS development |
| Android Studio | Android development |

---

## 🏗️ Application Architecture

CLAP24 follows a modular application architecture designed for maintainability and future scalability.

### Architecture Layers

**1. Presentation Layer**
- User interface
- Application screens
- Navigation
- Reusable UI components

**2. Models Layer**
- User models
- Post models
- Project models
- Opportunity models

**3. Services Layer**
- Authentication services
- Firestore operations
- Storage management
- Application data services

**4. Backend Layer**
- Firebase Authentication
- Cloud Firestore
- Firebase Storage

---

## 📂 Project Structure

```text
CLAP24/
│
├── android/
├── ios/
├── assets/
│
├── lib/
│   ├── main.dart
│   │
│   ├── models/
│   │   ├── post_model.dart
│   │   └── user_model.dart
│   │
│   ├── screens/
│   │   ├── home_page.dart
│   │   ├── profile_page.dart
│   │   ├── profile_setup.dart
│   │   └── post.dart
│   │
│   ├── services/
│   │   ├── auth_service.dart
│   │   └── post_service.dart
│   │
│   ├── widgets/
│   │
│   └── utils/
│
├── firebase.json
├── firestore.rules
├── pubspec.yaml
├── pubspec.lock
└── README.md
```

*Note: This is a representative structure. The actual directory structure may change as development progresses.*

---

## ⚙️ Getting Started

### Prerequisites

Install the following:

- Flutter SDK
- Dart SDK
- Android Studio or Xcode
- Visual Studio Code
- Git
- Firebase account

### 1. Clone the Repository

```bash
git clone https://github.com/YOUR-USERNAME/CLAP24.git
```

### 2. Navigate to the Project

```bash
cd CLAP24
```

### 3. Install Dependencies

```bash
flutter pub get
```

### 4. Configure Firebase

Create a Firebase project and configure Firebase for Android and iOS.

Add the required configuration files:

**Android**
```text
android/app/google-services.json
```

**iOS**
```text
ios/Runner/GoogleService-Info.plist
```

Enable the required Firebase services:

- Firebase Authentication
- Cloud Firestore
- Firebase Storage

Configure the required authentication providers.

### 5. Run the Application

```bash
flutter run
```

### 6. Check for Issues

```bash
flutter analyze
```

---

## 🎨 Design System

CLAP24 follows a clean, modern, and professional visual identity.

| Design Element | Value |
|---|---|
| Primary Color | `#704477` |
| Background Color | `#F8F8F9` |
| Primary Text | `#202027` |
| Secondary Text | `#85858F` |
| Typography | Roboto |
| UI Framework | Flutter Material |

The design focuses on simplicity, consistency, usability, and a professional creative-industry experience.

---

## 🚧 Development Status — Work in Progress

**CLAP24 is currently under active development.**

The application is being developed in multiple stages. While the core application structure and several functionalities are being implemented, some features are still incomplete or pending development.

### ✅ Implemented / Initial Development

- Flutter application setup.
- Initial application structure.
- UI theme and design system.
- Welcome and authentication screens.
- Firebase project integration.
- Email and password authentication implementation.
- Phone number OTP authentication implementation.
- Google Sign-In integration.
- Initial home screen and navigation.
- Initial profile and profile setup functionality.
- Firestore integration.
- Initial post model and post service.
- Initial Firestore security rules.

### ⏳ Pending Work

The following areas require further implementation, integration, testing, or refinement.

#### 1. User Profiles
- Complete profile creation and editing.
- Improve professional information management.
- Profile completion indicators.
- Profile visibility and privacy controls.

#### 2. Portfolio Management
- Complete portfolio upload functionality.
- Media organization and presentation.
- Portfolio editing and deletion.
- Improve portfolio viewing experience.

#### 3. Projects & Opportunities
- Complete project creation and management.
- Complete opportunity publishing.
- Improve project discovery.
- Add advanced search and filtering.

#### 4. Applications & Recruitment
- Complete opportunity application workflow.
- Application status management.
- Applicant management for project creators.
- Recruitment workflow improvements.

#### 5. Social & Communication
- Professional connection functionality.
- In-app messaging.
- Notifications.
- Collaboration features.

#### 6. Verified Project Credits
- Project contribution verification.
- Credit approval workflow.
- Professional experience history.
- Fraud prevention mechanisms.

#### 7. Backend & Security
- Complete Firestore database structure.
- Review and strengthen Firestore security rules.
- Complete Firebase Storage integration.
- Data validation and error handling.
- Backend performance optimization.

#### 8. Testing & Optimization
- Complete end-to-end testing.
- Android and iOS compatibility testing.
- UI/UX improvements.
- Performance optimization.
- Bug fixing and stability improvements.

> **Development Note:** The pending work listed above represents the planned development scope. Features may be implemented, modified, or reprioritized as the project evolves. A feature being listed in the project description does not necessarily mean it is fully functional in the current build.

---

## 🔮 Future Roadmap

CLAP24 aims to evolve into a comprehensive creative-industry ecosystem.

Planned enhancements include:

- Advanced professional discovery.
- Intelligent opportunity recommendations.
- Professional networking.
- Real-time messaging and notifications.
- Advanced portfolio management.
- Verified professional credentials.
- Project collaboration tools.
- Production house and organization profiles.
- Web-based platform.
- Global creative-industry expansion.

---

## 🎯 Target Audience

CLAP24 is designed for individuals and organizations across the creative industry.

- Actors and Performers
- Directors and Assistant Directors
- Cinematographers
- Video Editors
- Screenwriters and Scriptwriters
- Producers
- Musicians and Sound Designers
- Photographers
- Production Houses
- Casting Professionals
- Independent Creators
- Creative Students and Interns

---

## 🤝 Contributing

CLAP24 is an evolving project, and contributions, suggestions, and improvements are welcome.

To contribute:

1. Fork the repository.
2. Create a feature branch.
3. Implement your changes.
4. Commit your changes.
5. Submit a pull request.

---

## 📌 Project Information

| Detail | Information |
|---|---|
| Project Name | CLAP24 |
| Category | Film & Creative Industry Platform |
| Platform | Android & iOS |
| Frontend | Flutter |
| Backend | Firebase |
| Database | Cloud Firestore |
| Development Status | Work in Progress |
| Repository | GitHub |

---

## 📄 License

License details will be added in a future release.

---

<p align="center">

# CLAP24 🎬

**Connecting Creativity. Creating Opportunities.**

*Made for the Creative Industry.*

</p>
