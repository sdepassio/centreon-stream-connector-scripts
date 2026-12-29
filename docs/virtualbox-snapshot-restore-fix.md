# Résolution : Échec de restauration d'un snapshot Vagrant/VirtualBox

## Symptôme

```
VBoxManage: error: Failed to load unit 'vga' (VERR_SSM_DATA_UNIT_FORMAT_CHANGED)
VBoxManage: error: Details: code NS_ERROR_FAILURE (0x80004005), component ConsoleWrap, interface IConsole
```

## Causes possibles

### 1. Incompatibilité de version VirtualBox
Le snapshot a été créé avec une version de VirtualBox différente de celle actuellement installée. Le format du fichier d'état sauvegardé (`.sav`) n'est pas rétrocompatible entre versions.

### 2. Changement de contrôleur graphique
Le contrôleur graphique configuré dans la VM (VBoxVGA / VBoxSVGA / VMSVGA) ne correspond pas à celui enregistré dans le snapshot.

### 3. Extension Pack manquant ou mis à jour
Si le snapshot a été créé avec l'Extension Pack installé, son absence ou une version différente peut provoquer cette erreur.

### 4. État sauvegardé RAM incompatible (`Aborted-Saved`)
Un snapshot créé avec `vagrant snapshot save` (VM en cours d'exécution) sauvegarde l'état RAM. Cet état peut devenir illisible après un changement d'environnement.

---

## Diagnostic

```bash
# Version VirtualBox installée
VBoxManage --version

# Lister les snapshots et leur hiérarchie
VBoxManage snapshot "<nom-vm>" list --details

# Vérifier le contrôleur graphique de la VM
VBoxManage showvminfo "<nom-vm>" | grep -i "graphics\|vga\|display"

# Vérifier les Extension Packs installés
VBoxManage list extpacks
```

---

## Résolution

### Cas standard : état RAM incompatible (le plus fréquent)

C'est la solution qui a fonctionné. Le snapshot contient un état RAM incompatible.
Le disque est restauré correctement, seul l'état RAM est abandonné (la VM redémarre à froid).

```bash
# 1. Restaurer le snapshot (disque uniquement, ignore l'erreur de démarrage)
VBoxManage snapshot "<nom-vm>" restore "<nom-snapshot>"

# 2. Abandonner l'état RAM sauvegardé
VBoxManage discardstate "<nom-vm>"

# 3. (Optionnel) Modifier le contrôleur graphique si nécessaire
VBoxManage modifyvm "<nom-vm>" --graphicscontroller vboxsvga
# Autres valeurs possibles : vboxvga, vmsvga

# 4. Démarrer la VM
VBoxManage startvm "<nom-vm>" --type headless
```

### Cas : VM bloquée en état `Aborted-Saved` (impossible de modifier la VM)

Si `VBoxManage modifyvm` retourne `The machine is not mutable (state is Aborted-Saved)`, il faut d'abord abandonner l'état sauvegardé :

```bash
VBoxManage discardstate "<nom-vm>"
# Puis appliquer les modifications souhaitées
```

### Cas : incompatibilité de version VirtualBox

Vérifier si VirtualBox a été mis à jour entre la création du snapshot et la restauration. Si oui, soit :

- **Rétrograder VirtualBox** à la version utilisée lors de la création du snapshot
- **Recréer le snapshot** avec la version actuelle

### Cas : Extension Pack manquant

```bash
# Vérifier
VBoxManage list extpacks

# Télécharger et installer la version correspondant à VirtualBox
# https://www.virtualbox.org/wiki/Downloads
VBoxManage extpack install Oracle_VirtualBox_Extension_Pack-<version>.vbox-extpack
```

---

## Bonnes pratiques pour éviter le problème

- Créer les snapshots avec la VM **éteinte** (`vagrant halt` puis `vagrant snapshot save`) pour éviter les problèmes d'état RAM.
- Ne pas mettre à jour VirtualBox tant que des snapshots importants existent.
- Après une mise à jour de VirtualBox, recréer les snapshots critiques.