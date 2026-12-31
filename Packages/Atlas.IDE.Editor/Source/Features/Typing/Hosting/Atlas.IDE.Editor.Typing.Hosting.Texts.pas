/// <summary>Texte von Blockkommentar, Einfügen mit uses, Einfügen als Delphi-Typen und gelernten Vorschlägen im
/// Editor, deutsch und englisch (#3093, #2558, #1890).</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTypingUiTextId = (
    SmartPasteName, SmartPasteNone, SmartPasteOne, SmartPasteTitle, SmartPasteNoUnit, SmartPasteAccept,
    SmartPasteCancel, ToggleBlockCommentRefused, PasteAsRootName, PasteAsEmpty, PasteAsNothing, PasteAsTooLarge,
    PasteAsNoServer);

  TAtlasTypingUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasTypingUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTypingUiTextId; const AArgs: array of const): string; static;
  end;

  /// <summary>Texte der gelernten Vorschläge (#1890).</summary>
  TAtlasLearnedText = (Title, Intro, Empty, NoServer, ColumnTrigger, ColumnFollow, ColumnShare, ColumnCount,
    ColumnOrigin, ColumnUsed, OriginProject, OriginTeam, Used, Forget, GoToExample, Close);

  /// <summary>Texte zu TAtlasLearnedText.</summary>
  TAtlasLearnedTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasLearnedText): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTypingUiTextId] of string = (
    ('Einfügen mit uses-Ergänzung',
     'Keine Unit ergänzen',
     'Unit ergänzen: %s',
     '%d Units ergänzen: %s',
     'keine',
     'Übernehmen (Enter)',
     'Verwerfen (Esc)',
     'Blockkommentar: Die Markierung enthält } und *), nichts geändert.',
     'Name des Wurzeltyps:',
     'Einfügen als Delphi-Typen: Die Zwischenablage enthält keinen Text.',
     'Einfügen als Delphi-Typen: weder JSON noch Tabelle (CSV, TSV, Markdown) erkannt, nichts eingefügt.',
     'Einfügen als Delphi-Typen: Die Zwischenablage ist größer als 1 MB, nichts eingefügt.',
     'Einfügen als Delphi-Typen: Der Atlas-Server läuft nicht.'),
    ('Paste with uses completion',
     'Add no unit',
     'Add unit: %s',
     'Add %d units: %s',
     'none',
     'Accept (Enter)',
     'Discard (Esc)',
     'Block comment: the selection contains } and *), nothing changed.',
     'Name of the root type:',
     'Paste as Delphi types: the clipboard holds no text.',
     'Paste as Delphi types: neither JSON nor a table (CSV, TSV, Markdown) found, nothing pasted.',
     'Paste as Delphi types: the clipboard is larger than 1 MB, nothing pasted.',
     'Paste as Delphi types: the Atlas server is not running.'));

  cLearnedTexts: array[TAtlasLearnedText] of TAtlasUiText = (
    (De: 'Gelernte Vorschläge'; En: 'Learned suggestions'),
    (De: 'Was im Projekt meist auf einen Auslöser folgt. Das Kästchen schaltet ein Muster ab, „Vergessen“ löscht, ' +
      'wie ' + 'oft es übernommen oder verworfen wurde.';
     En: 'What usually follows a trigger in the project. The check box turns a pattern off, "Forget" clears how ' +
      'often ' + 'it was accepted or discarded.'),
    (De: 'Noch keine Muster ab zwei Stellen. Atlas lernt beim Indizieren aus dem Projekt und aus ' +
      'suggestions.patterns ' + 'in atlas.json.';
     En: 'No patterns with two or more places yet. Atlas learns while indexing the project and from ' +
      'suggestions.patterns in atlas.json.'),
    (De: 'Die Liste ist nicht verfügbar: Der Atlas-Server läuft nicht oder antwortet nicht.';
     En: 'The list is not available: the Atlas server is not running or does not answer.'),
    (De: 'Auslöser'; En: 'Trigger'),
    (De: 'Folge'; En: 'Follow-up'),
    (De: 'Anteil'; En: 'Share'),
    (De: 'Stellen'; En: 'Places'),
    (De: 'Herkunft'; En: 'Origin'),
    (De: 'Genutzt'; En: 'Used'),
    (De: 'Projekt'; En: 'Project'),
    (De: 'atlas.json'; En: 'atlas.json'),
    (De: '%d× übernommen, %d× verworfen'; En: '%d× accepted, %d× discarded'),
    (De: 'Vergessen'; En: 'Forget'),
    (De: 'Zum Beleg'; En: 'Go to example'),
    (De: 'Schließen'; En: 'Close'));

{ TAtlasTypingUiTexts }

class function TAtlasTypingUiTexts.Text(AId: TAtlasTypingUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTypingUiTexts.Fmt(AId: TAtlasTypingUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

{ TAtlasLearnedTexts }

class function TAtlasLearnedTexts.Text(AId: TAtlasLearnedText): string;
begin
  Result := cLearnedTexts[AId].Text;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Typing.Hosting.Texts', cLearnedTexts);

end.
