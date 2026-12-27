import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';

/// Short facts in equal columns, or two by two when the text is large.
class ListingFacts extends StatelessWidget {
  final List<(String, String)> facts;

  const ListingFacts(this.facts, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final perRow = large ? 2 : facts.length;
    Widget fit(Text text) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: text,
    );
    return Column(
      children: [
        for (var i = 0; i < facts.length; i += perRow)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : LivoraTokens.space12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var c = i; c < i + perRow; c++) ...[
                  if (c > i) const SizedBox(width: LivoraTokens.space8),
                  Expanded(
                    child:
                        c >= facts.length
                            ? const SizedBox()
                            : MergeSemantics(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  fit(Text(facts[c].$1, style: t.caption)),
                                  fit(
                                    Text(
                                      facts[c].$2.isEmpty ? '–' : facts[c].$2,
                                      semanticsLabel:
                                          facts[c].$2.isEmpty
                                              ? 'Not given'
                                              : null,
                                      style: t.body.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
