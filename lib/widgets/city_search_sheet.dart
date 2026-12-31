import 'package:material_ui/material_ui.dart';

import '../controllers/atmos_controller.dart';
import '../models/location_model.dart';
import '../services/api_client.dart';
import 'liquid_glass.dart';

Future<LocationModel?> showCitySearchSheet(
  BuildContext context, {
  required AtmosController controller,
  required String title,
  required String hintText,
  bool markSavedPlaces = false,
}) {
  return showModalBottomSheet<LocationModel>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (context) => _CitySearchSheet(
      controller: controller,
      title: title,
      hintText: hintText,
      markSavedPlaces: markSavedPlaces,
    ),
  );
}

class _CitySearchSheet extends StatefulWidget {
  final AtmosController controller;
  final String title;
  final String hintText;
  final bool markSavedPlaces;

  const _CitySearchSheet({
    required this.controller,
    required this.title,
    required this.hintText,
    required this.markSavedPlaces,
  });

  @override
  State<_CitySearchSheet> createState() => _CitySearchSheetState();
}

class _CitySearchSheetState extends State<_CitySearchSheet> {
  final TextEditingController _textController = TextEditingController();

  List<LocationModel> _results = [];
  bool _isSearching = false;
  bool _hasSearched = false;
  String? _errorMessage;
  String? _lastCompletedQuery;
  int _searchToken = 0;

  static const Color _silver = Color(0xFFBDBDBD);

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _performSearch({bool force = false}) async {
    final query = _textController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _errorMessage = 'Enter a city name to search.';
        _results = [];
        _hasSearched = false;
      });
      return;
    }

    if (!force &&
        _isSearching &&
        _lastCompletedQuery == query.toLowerCase()) {
      return;
    }
    if (!force &&
        _hasSearched &&
        _errorMessage == null &&
        _lastCompletedQuery == query.toLowerCase()) {
      return;
    }

    FocusScope.of(context).unfocus();
    final token = ++_searchToken;

    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _lastCompletedQuery = query.toLowerCase();
    });

    try {
      final results = await widget.controller.searchCities(query);
      if (!mounted || token != _searchToken) return;

      setState(() {
        _results = results;
        _isSearching = false;
        _hasSearched = true;
        _errorMessage = results.isEmpty
            ? 'No matching cities found for "$query".'
            : null;
      });
    } on AppNetworkException catch (error) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _isSearching = false;
        _hasSearched = true;
        _results = [];
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _isSearching = false;
        _hasSearched = true;
        _results = [];
        _errorMessage = 'Could not search cities right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * 0.78;

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0A0B0E),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Close search',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LiquidGlass(
                    radius: 18,
                    blur: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          color: _silver,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            autofocus: true,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _performSearch(),
                            onChanged: (_) {
                              if (_errorMessage != null) {
                                setState(() => _errorMessage = null);
                              }
                            },
                            decoration: InputDecoration(
                              hintText: widget.hintText,
                              hintStyle: const TextStyle(
                                color: Colors.white38,
                                fontSize: 14,
                              ),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        if (_textController.text.isNotEmpty && !_isSearching)
                          IconButton(
                            tooltip: 'Clear text',
                            onPressed: () {
                              _textController.clear();
                              setState(() {
                                _results = [];
                                _hasSearched = false;
                                _errorMessage = null;
                                _lastCompletedQuery = null;
                              });
                            },
                            icon: const Icon(
                              Icons.clear_rounded,
                              color: Colors.white38,
                              size: 18,
                            ),
                          ),
                        IconButton(
                          tooltip: 'Search city',
                          onPressed: _isSearching ? null : _performSearch,
                          icon: _isSearching
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: _buildBody(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isSearching && _results.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 34),
        child: Center(
          child: Text(
            'Searching locations...',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 13,
              letterSpacing: 0.4,
            ),
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_off_outlined,
              color: Colors.white38,
              size: 32,
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
            if (_textController.text.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => _performSearch(force: true),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Text(
          'Search by city name to view matching regions and countries.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white38,
            fontSize: 12.5,
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const BouncingScrollPhysics(),
        itemCount: _results.length,
        separatorBuilder: (_, _) => Divider(
          height: 1,
          color: Colors.white.withValues(alpha: 0.08),
        ),
        itemBuilder: (context, index) {
          final location = _results[index];
          final isSaved = widget.markSavedPlaces &&
              widget.controller.isPlaceSaved(location);
          final subtitle = location.regionCountry.isNotEmpty
              ? location.regionCountry
              : location.coordinatesLabel;

          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            leading: const Icon(
              Icons.place_outlined,
              color: _silver,
              size: 20,
            ),
            title: Text(
              location.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: Text(
              subtitle,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12.5,
              ),
            ),
            trailing: isSaved
                ? const Text(
                    'SAVED',
                    style: TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      letterSpacing: 1.2,
                    ),
                  )
                : Icon(
                    widget.markSavedPlaces
                        ? Icons.add_circle_outline_rounded
                        : Icons.arrow_forward_ios_rounded,
                    color: _silver,
                    size: widget.markSavedPlaces ? 20 : 14,
                  ),
            onTap: isSaved ? null : () => Navigator.of(context).pop(location),
          );
        },
      ),
    );
  }
}
