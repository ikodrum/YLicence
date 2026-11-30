# YLicence

Application moderne et minimaliste sous **Windows** et **Android** (`com.fouassi.ylicence`) pour la gestion centralisée des licences logicielles, du parc matériel, des clients, des documents et des équipes via **Supabase**.

## Modules inclus

- **Dashboard** : vue globale (licences actives, postes utilisés, parc matériel, clients, alertes urgentes, estimation des coûts annuels).
- **Software Licenses** : clés (masquage + copie rapide), type de licence, éditeur, activation, renouvellement, expiration, cycles de facturation et sièges.
- **Hardware** : appareils, numéros de série, codes inventaire, garanties, prix d'achat et fournisseurs.
- **Clients** : annuaire clients permettant de lier licences, équipements et documents à chaque client.
- **Associations** : liaison `Licence ↔ Appareil` avec allocation de postes et synchronisation automatique de `seats_used` côté PostgreSQL.
- **Alertes** : suivi en temps réel des expirations, renouvellements et fins de garantie avec acquittement/report (30 jours).
- **Documents** : factures, contrats, justificatifs et certificats stockés dans le bucket privé Supabase Storage `documents` (RLS par organisation).
- **Organisation** : multi-organisations et gestion des membres (`owner`, `admin`, `editor`, `viewer`) + invitations par e-mail.
- **Backup** : export complet JSON, exports CSV (Licences, Matériel, Clients), restauration JSON et journal des sauvegardes.

## Backend Supabase

- Projet : `YLicence` (`https://lcurkxkouemddgvwqgvb.supabase.co`)
- Migrations SQL : [supabase/migrations](supabase/migrations)
- RLS activé sur l'ensemble des tables publiques et sur le bucket privé `documents`.

## Build & Setup

### Tests et analyse
```bash
flutter analyze
flutter test
```

### Build automatique avec incrémentation de version
Chaque exécution incrémente automatiquement `pubspec.yaml`, `lib/core/config/app_version.dart` et `installer/YLicence.iss` (`1.0.0+1` → `1.0.1+2`), lance les tests et génère les livrables :
```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_release.ps1
```
Options disponibles : `-Bump patch|minor|major|build|none`, `-Target all|windows|android`, `-SkipTests`.

### Commandes manuelles
```bash
flutter build windows --release
"%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe" installer\YLicence.iss
flutter build apk --release
```
