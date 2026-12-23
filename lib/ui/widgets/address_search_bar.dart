import 'dart:async';

import 'package:flutter/material.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/services/geocoding_service.dart';
import 'package:scelta_medico_app/ui/theme.dart';

class AddressSearchBar extends StatefulWidget {
  const AddressSearchBar({
    super.key,
    required this.geocodingService,
    required this.userLocation,
    required this.locatingGps,
    required this.onSelectLocation,
    required this.onClearLocation,
    required this.onTapGps,
  });

  final GeocodingService geocodingService;
  final UserLocation? userLocation;
  final bool locatingGps;
  final ValueChanged<UserLocation> onSelectLocation;
  final VoidCallback onClearLocation;
  final VoidCallback onTapGps;

  @override
  State<AddressSearchBar> createState() => _AddressSearchBarState();
}

class _AddressSearchBarState extends State<AddressSearchBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;
  List<AddressSuggestion> _suggestions = const [];
  bool _searching = false;
  bool _searchedEmpty = false;
  int _searchSeq = 0;

  @override
  void initState() {
    super.initState();
    if (widget.userLocation != null) {
      _controller.text = widget.userLocation!.label;
    }
  }

  @override
  void didUpdateWidget(covariant AddressSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userLocation != oldWidget.userLocation) {
      final nextText = widget.userLocation?.label ?? '';
      if (_controller.text != nextText && !_focusNode.hasFocus) {
        _controller.text = nextText;
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() {
        _suggestions = const [];
        _searching = false;
        _searchedEmpty = false;
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchedEmpty = false;
    });
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _runSearch(value, autoPickFirst: false);
    });
  }

  Future<void> _runSearch(String value, {required bool autoPickFirst}) async {
    final trimmed = value.trim();
    if (trimmed.length < 3) return;
    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _searchedEmpty = false;
    });

    final isEn = mounted && AppStrings.of(context).isEn;
    final results = await widget.geocodingService.searchAddresses(
      trimmed,
      english: isEn,
    );
    if (!mounted || seq != _searchSeq) return;

    if (autoPickFirst && results.isNotEmpty) {
      _pickSuggestion(results.first);
      return;
    }

    setState(() {
      _suggestions = results;
      _searching = false;
      _searchedEmpty = results.isEmpty;
    });
  }

  void _onSubmit(String value) {
    _debounce?.cancel();
    if (_suggestions.isNotEmpty) {
      _pickSuggestion(_suggestions.first);
    } else {
      _runSearch(value, autoPickFirst: true);
    }
  }

  void _pickSuggestion(AddressSuggestion s) {
    _debounce?.cancel();
    _searchSeq++;
    _controller.text = s.fullLabel;
    setState(() {
      _suggestions = const [];
      _searching = false;
      _searchedEmpty = false;
    });
    _focusNode.unfocus();
    widget.onSelectLocation(UserLocation(
      lat: s.lat,
      lon: s.lon,
      label: s.fullLabel,
      isGps: false,
    ));
  }

  void _clear() {
    _debounce?.cancel();
    _searchSeq++;
    _controller.clear();
    setState(() {
      _suggestions = const [];
      _searching = false;
      _searchedEmpty = false;
    });
    widget.onClearLocation();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          elevation: 2,
          shadowColor: Colors.black12,
          borderRadius: BorderRadius.circular(14),
          color: Colors.white,
          child: Row(
            children: [
              const SizedBox(width: 12),
              Icon(
                widget.userLocation != null
                    ? Icons.place_rounded
                    : Icons.search_rounded,
                color: widget.userLocation != null
                    ? AppTheme.primaryTeal
                    : const Color(0xFF64748B),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  label: s.searchAddressSemantic,
                  textField: true,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    onChanged: _onQueryChanged,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _onSubmit,
                    decoration: InputDecoration(
                      hintText: s.searchAddressHint,
                      hintStyle: const TextStyle(
                          fontSize: 14, color: AppTheme.textMuted),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              if (_controller.text.isNotEmpty || widget.userLocation != null)
                IconButton(
                  tooltip: s.clearAddressTooltip,
                  onPressed: _clear,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              Container(
                height: 24,
                width: 1,
                color: const Color(0xFFE2E8F0),
              ),
              IconButton(
                tooltip: s.useGpsTooltip,
                onPressed: widget.locatingGps ? null : widget.onTapGps,
                icon: widget.locatingGps
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.my_location_rounded,
                        color: widget.userLocation?.isGps == true
                            ? AppTheme.primaryTeal
                            : const Color(0xFF475569),
                        size: 21,
                      ),
              ),
            ],
          ),
        ),
        if (_suggestions.isNotEmpty)
          Semantics(
            liveRegion: true,
            label: s.suggestionsFoundSemantic(_suggestions.length),
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              constraints: const BoxConstraints(maxHeight: 240),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFCBD5E1)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1F0F172A),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: _suggestions.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final s = _suggestions[index];
                  return ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: AppTheme.primaryTeal,
                    ),
                    title: Text(
                      s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: s.subtitle.isEmpty
                        ? null
                        : Text(
                            s.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                    onTap: () => _pickSuggestion(s),
                  );
                },
              ),
            ),
          )
        else if (_searchedEmpty && !_searching)
          Semantics(
            liveRegion: true,
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 16, color: AppTheme.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.noAddressFound,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
