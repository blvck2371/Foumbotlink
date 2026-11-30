import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/pro_listing.dart';
import '../../services/auth_service.dart';
import '../../services/directory_service.dart';
import '../../services/user_profile_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../utils/local_media.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/feed_image.dart';
import '../../widgets/foumbot_app_bar.dart';
import '../../widgets/foumbot_loader.dart';
import '../../widgets/form_field_box.dart';

/// Créer ou modifier sa fiche dans l'annuaire.
///
/// Argument : la fiche existante, ou `null` pour une création. Renvoie la
/// fiche enregistrée, ou `false` si elle a été retirée.
class ProEditScreen extends StatefulWidget {
  const ProEditScreen({super.key});

  @override
  State<ProEditScreen> createState() => _ProEditScreenState();
}

class _ProEditScreenState extends State<ProEditScreen> {
  final _service = Get.find<DirectoryService>();
  final _auth = Get.find<AuthService>();
  /// Le formulaire est découpé en étapes courtes : une clé de formulaire
  /// par étape, pour ne valider que les champs affichés.
  static const _stepTitles = [
    'Votre activité',
    'Vos photos',
    'Vous contacter',
    'Présentation',
  ];
  final _stepKeys = List.generate(4, (_) => GlobalKey<FormState>());
  int _step = 0;

  final _name = TextEditingController();
  final _trade = TextEditingController();
  final _description = TextEditingController();
  final _quartier = TextEditingController();
  final _hours = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();

  ProListing? _existing;
  ProCategory? _category;

  /// URLs déjà en ligne et fichiers locaux à envoyer, dans l'ordre
  /// d'affichage. La première photo sert de vignette dans la liste.
  final _photos = <String>[];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    _existing = arg is ProListing ? arg : null;
    _prefill();
  }

  Future<void> _prefill() async {
    final profile = Get.find<UserProfileService>().profile.value;
    final e = _existing;
    if (e != null) {
      _name.text = e.name;
      _category = e.category;
      _trade.text = e.trade;
      _description.text = e.description;
      _quartier.text = e.quartier;
      _hours.text = e.hours;
      _photos.addAll(e.photos);
      try {
        final c = await _service.contact(e.id);
        _phone.text = c.phone;
        _whatsapp.text = c.whatsapp;
      } on Object catch (_) {}
    } else {
      _name.text = profile?.displayName ?? '';
      _phone.text = profile?.phoneNumber ?? '';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    for (final c in [
      _name, _trade, _description, _quartier, _hours, _phone, _whatsapp,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Photos réduites à 1280 px, qualité 70 : assez pour montrer un
  /// travail, sans coûter son forfait à chaque habitant qui ouvre la fiche.
  Future<void> _pickPhotos() async {
    final room = ProListing.maxPhotos - _photos.length;
    if (room <= 0) return;
    final picked = await ImagePicker().pickMultiImage(
      limit: room,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 70,
    );
    if (!mounted || picked.isEmpty) return;
    setState(() => _photos.addAll(picked.take(room).map((f) => f.path)));
  }

  /// Vérifie l'étape [step] ; renvoie faux (et prévient) si elle est
  /// incomplète.
  bool _validateStep(int step) {
    if (!(_stepKeys[step].currentState?.validate() ?? true)) return false;
    if (step == 0 && _category == null) {
      Get.snackbar('Annuaire', 'Choisissez votre métier.',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
    if (step == 1 && _photos.isEmpty) {
      Get.snackbar('Annuaire', 'Ajoutez au moins une photo de votre activité.',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
    return true;
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (!_validateStep(_step)) return;
    if (_step < _stepTitles.length - 1) {
      setState(() => _step++);
    } else {
      _save();
    }
  }

  /// Retour à l'étape précédente ; à la première, quitte l'écran.
  void _previous() {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      Get.back();
    } else {
      setState(() => _step--);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final e = _existing;
    final listing = ProListing(
      id: _auth.uid,
      name: _name.text.trim(),
      category: _category!,
      trade: _trade.text.trim(),
      description: _description.text.trim(),
      quartier: _quartier.text.trim(),
      hours: _hours.text.trim(),
      photoUrl: Get.find<UserProfileService>().profile.value?.photoUrl,
      ratingCount: e?.ratingCount ?? 0,
      ratingAvg: e?.ratingAvg ?? 0,
      rankScore: e?.rankScore ?? ProListing.rankPrior,
      createdAt: e?.createdAt,
    );
    try {
      final saved = await _service.save(
        listing,
        ProContact(phone: _phone.text.trim(), whatsapp: _whatsapp.text.trim()),
        photos: _photos,
        previousPhotos: e?.photos ?? const [],
      );
      Get.back(result: saved);
    } on Object catch (err) {
      if (mounted) setState(() => _saving = false);
      Get.snackbar('Annuaire', 'Enregistrement impossible : $err',
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      title: 'Retirer ma fiche ?',
      message: 'Vous n’apparaîtrez plus dans l’annuaire. Vos avis sont '
          'conservés si vous recréez une fiche.',
      confirmLabel: 'Retirer',
    );
    if (!ok) return;
    try {
      await _service.delete(_auth.uid);
      Get.back(result: false);
    } on Object catch (err) {
      Get.snackbar('Annuaire', 'Suppression impossible : $err',
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Widget _photoPicker(bool isDark, Color muted) {
    const size = 100.0;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < _photos.length; i++)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: size,
                  height: size,
                  child: LocalMedia.isLocal(_photos[i])
                      ? Image(
                          image: LocalMedia.image(_photos[i]),
                          fit: BoxFit.cover,
                        )
                      : FeedNetworkImage(url: _photos[i], isDark: isDark),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: Material(
                  color: AppColors.black.withValues(alpha: 0.6),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _photos.removeAt(i)),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.close, size: 16, color: AppColors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (_photos.length < ProListing.maxPhotos)
          InkWell(
            onTap: _pickPhotos,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: isDark ? AppColors.blackElevated : AppColors.whiteSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.orange.withValues(alpha: 0.5)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_a_photo_outlined, color: AppColors.orange),
                  const SizedBox(height: 6),
                  Text(
                    'Ajouter',
                    style: GoogleFonts.manrope(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// « Étape 2 sur 4 · Vos photos » et une barre segmentée.
  Widget _progress(Color ink, Color muted) {
    final n = _stepTitles.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < n; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= _step
                          ? AppColors.orange
                          : muted.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'ÉTAPE ${_step + 1} SUR $n',
            style: GoogleFonts.manrope(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: AppColors.orange,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _stepTitles[_step],
            style: GoogleFonts.spaceGrotesk(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _navBar(bool isDark, Color ink) {
    final last = _step == _stepTitles.length - 1;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Row(
          children: [
            if (_step > 0) ...[
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: _saving ? null : _previous,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    shape: shape,
                    side: BorderSide(
                      color: isDark
                          ? AppColors.blackElevated
                          : AppColors.black.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Text(
                    'Retour',
                    style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _saving ? null : _next,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orangeReadable,
                    shape: shape,
                  ),
                  child: _saving
                      ? const FoumbotLoader.button()
                      : Text(
                          !last
                              ? 'Continuer'
                              : _existing == null
                                  ? 'Publier ma fiche'
                                  : 'Enregistrer',
                          style: GoogleFonts.manrope(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _activityStep(
    Widget Function(String) label,
    _FieldBuilder field,
    Color ink,
    Color muted,
  ) {
    final isDark = Get.find<ThemeController>().isDarkMode;
    return [
      Text(
        'Votre fiche apparaît dans l’annuaire de la commune. '
        'Les habitants qui vous contactent pourront vous noter.',
        style: GoogleFonts.manrope(fontSize: 13.5, height: 1.45, color: muted),
      ),
      label('Nom affiché *'),
      field(
        _name,
        'Ex. Froid Service Foumbot, Jean le frigoriste',
        maxLength: 60,
        validator: (v) =>
            (v ?? '').trim().length < 2 ? 'Indiquez un nom' : null,
      ),
      label('Métier *'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in ProCategory.values)
            ChoiceChip(
              avatar: Icon(
                c.icon,
                size: 16,
                color: _category == c ? AppColors.white : ink,
              ),
              label: Text(c.label),
              selected: _category == c,
              showCheckmark: false,
              onSelected: (_) => setState(() => _category = c),
              selectedColor: AppColors.orangeReadable,
              backgroundColor:
                  isDark ? AppColors.blackElevated : AppColors.whiteSoft,
              side: BorderSide.none,
              labelStyle: GoogleFonts.manrope(
                fontWeight: FontWeight.w700,
                color: _category == c ? AppColors.white : ink,
              ),
            ),
        ],
      ),
      label(_category == ProCategory.autre ? 'Votre métier *' : 'Spécialité'),
      field(
        _trade,
        'Ex. Climatisation, chambres froides',
        maxLength: 60,
        validator: (v) =>
            _category == ProCategory.autre && (v ?? '').trim().isEmpty
                ? 'Précisez votre métier'
                : null,
      ),
    ];
  }

  List<Widget> _photosStep(
    Widget Function(String) label,
    bool isDark,
    Color muted,
  ) => [
        Text(
          'Au moins une photo : vos réalisations, votre atelier, votre '
          'matériel. Les habitants choisissent plus volontiers un pro qui '
          'montre son travail. La première sert de vignette.',
          style: GoogleFonts.manrope(fontSize: 13.5, height: 1.45, color: muted),
        ),
        label('Photos * (${_photos.length}/${ProListing.maxPhotos})'),
        _photoPicker(isDark, muted),
      ];

  List<Widget> _contactStep(
    Widget Function(String) label,
    _FieldBuilder field,
  ) => [
        label('Téléphone *'),
        field(
          _phone,
          'Ex. 6 77 12 34 56',
          keyboard: TextInputType.phone,
          validator: (v) =>
              (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 8
                  ? 'Numéro invalide'
                  : null,
        ),
        label('WhatsApp (si différent)'),
        field(
          _whatsapp,
          'Laisser vide si c’est le même numéro',
          keyboard: TextInputType.phone,
        ),
        label('Quartier'),
        field(_quartier, 'Ex. Centre-ville, près du marché', maxLength: 60),
        label('Horaires'),
        field(_hours, 'Ex. Lun–Sam, 8 h–18 h', maxLength: 60),
      ];

  List<Widget> _presentationStep(
    Widget Function(String) label,
    _FieldBuilder field,
    Color muted,
  ) => [
        Text(
          'Facultatif, mais une courte présentation rassure les habitants.',
          style: GoogleFonts.manrope(fontSize: 13.5, height: 1.45, color: muted),
        ),
        label('Présentation'),
        field(
          _description,
          'Vos services, votre expérience, vos zones d’intervention…',
          maxLines: 6,
          maxLength: 600,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.find<ThemeController>().isDarkMode;
      final ink = isDark ? AppColors.white : AppColors.black;
      final muted = isDark ? AppColors.whiteMuted : AppColors.gray;

      Widget label(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(
          text,
          style: GoogleFonts.manrope(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
      );

      Widget field(
        TextEditingController ctrl,
        String hint, {
        int maxLines = 1,
        int? maxLength,
        TextInputType? keyboard,
        String? Function(String?)? validator,
      }) => FormFieldBox(
        isDark: isDark,
        child: TextFormField(
          controller: ctrl,
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: keyboard,
          validator: validator,
          style: GoogleFonts.manrope(color: ink, fontSize: 15),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            hintText: hint,
            hintStyle: GoogleFonts.manrope(color: muted),
            counterStyle: GoogleFonts.manrope(color: muted),
          ),
        ),
      );

      return Scaffold(
        backgroundColor: isDark ? AppColors.black : AppColors.white,
        appBar: FoumbotAppBar(
          isDark: isDark,
          title: _existing == null ? 'Créer ma fiche pro' : 'Modifier ma fiche',
          actions: [
            if (_existing != null)
              IconButton(
                tooltip: 'Retirer ma fiche',
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              ),
          ],
        ),
        body: _loading
            ? const Center(child: FoumbotLoader())
            : PopScope(
                // Le retour système recule d'une étape au lieu de quitter
                // le formulaire et de perdre la saisie.
                canPop: _step == 0,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) _previous();
                },
                child: Column(
                  children: [
                    _progress(ink, muted),
                    Expanded(
                      child: Form(
                        key: _stepKeys[_step],
                        child: ListView(
                          key: ValueKey(_step),
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          children: switch (_step) {
                            0 => _activityStep(label, field, ink, muted),
                            1 => _photosStep(label, isDark, muted),
                            2 => _contactStep(label, field),
                            _ => _presentationStep(label, field, muted),
                          },
                        ),
                      ),
                    ),
                    _navBar(isDark, ink),
                  ],
                ),
              ),
      );
    });
  }
}

typedef _FieldBuilder = Widget Function(
  TextEditingController ctrl,
  String hint, {
  int maxLines,
  int? maxLength,
  TextInputType? keyboard,
  String? Function(String?)? validator,
});
