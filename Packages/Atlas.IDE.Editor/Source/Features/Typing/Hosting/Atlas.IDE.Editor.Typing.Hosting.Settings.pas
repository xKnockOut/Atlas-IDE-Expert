/// <summary>Einstellungen der Tipphilfen, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Typing.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.IDE.Editor.Framework.SettingChoices;

type
  /// <summary>Einstellungen: Tipphilfen.</summary>
  TAtlasTypingValues = record
    /// <summary>Gelernte Vorschläge als Schattentext nach einem Auslöser (#1890, suggestions.learned).</summary>
    SuggestionsLearned: Boolean;
    /// <summary>Kommentar beim Enter fortsetzen (#696, editor.continueComments).</summary>
    ContinueComments: Boolean;
    /// <summary>Auch //-Zeilen fortsetzen, nicht nur /// (#696, editor.continueComments.lineComments).</summary>
    ContinueCommentsLineComments: Boolean;
    /// <summary>Aufzählungen fortsetzen und hochzählen (#696, editor.continueComments.lists).</summary>
    ContinueCommentsLists: Boolean;
    /// <summary>Präfix in Blockkommentaren, etwa ' * '; leer = nur einrücken (#696,
    /// editor.continueComments.blockPrefix).</summary>
    ContinueCommentsBlockPrefix: string;
    /// <summary>begin/end ergänzen: cBeginEndAlways, cBeginEndMultiLine, cBeginEndNever (#697,
    /// editor.completeStatement.beginEnd).</summary>
    CompleteStatementBeginEnd: string;
    /// <summary>Gerüst nach try: cTryKindFinally, cTryKindExcept, cTryKindAsk (#697,
    /// editor.completeStatement.tryKind).</summary>
    CompleteStatementTryKind: string;
    /// <summary>Methodenrumpf anlegen (#697, editor.completeStatement.methodBody).</summary>
    CompleteStatementMethodBody: Boolean;
    /// <summary>JSON-Objekte beim Einfügen als Delphi-Typen: cPasteAsRecord, cPasteAsClass (#2558,
    /// editor.pasteAs.objectKind).</summary>
    PasteAsObjectKind: string;
    /// <summary>Nächste Zeile eines erkannten Musters als Schattentext vorschlagen (#671, editor.continuePattern).
    /// </summary>
    ContinuePattern: Boolean;
    /// <summary>Mindestzahl gleichförmiger Zeilen, cMinPatternLines bis cMaxPatternLines (#671,
    /// editor.continuePattern.minLines).</summary>
    ContinuePatternMinLines: Integer;
    /// <summary>Mehrzeilig: Kommentarzeichen in eigene Zeilen (#703).</summary>
    ToggleBlockCommentOwnLines: Boolean;
    /// <summary>Mehrzeilige Anweisungen als Ganzes: Bezug ist ihr Ende bzw. Anfang (#700).</summary>
    NewLineAroundStatementAware: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTypingValues.</summary>
  TAtlasTypingSettings = class(TAtlasModuleSettings<TAtlasTypingValues>)
  public const
    /// <summary>Werte von editor.completeStatement.beginEnd (#697).</summary>
    cBeginEndAlways = TAtlasTypingChoices.cBeginEndAlways;
    cBeginEndMultiLine = TAtlasTypingChoices.cBeginEndMultiLine;
    cBeginEndNever = TAtlasTypingChoices.cBeginEndNever;
    /// <summary>Werte von editor.completeStatement.tryKind (#697).</summary>
    cTryKindFinally = TAtlasTypingChoices.cTryKindFinally;
    cTryKindExcept = TAtlasTypingChoices.cTryKindExcept;
    cTryKindAsk = TAtlasTypingChoices.cTryKindAsk;
    /// <summary>Werte von editor.pasteAs.objectKind (#2558): JSON-Objekte als Record oder Klasse.</summary>
    cPasteAsRecord = TAtlasTypingChoices.cPasteAsRecord;
    cPasteAsClass = TAtlasTypingChoices.cPasteAsClass;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTypingValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasTypingValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

const
  /// <summary>Muster fortsetzen (#671): Mindestzahl gleichförmiger Zeilen.</summary>
  cMinPatternLines = 2;
  cMaxPatternLines = 5;

/// <summary>Präfix für Blockkommentare (#696): Steuerzeichen werden Leerzeichen, höchstens acht Zeichen; Leerraum
/// am Rand bleibt (' * ').</summary>
function NormalizedBlockPrefix(const AText: string): string;
const
  cMaxBlockPrefix = 8;
begin
  Result := ControlCharsAsSpaces(Copy(AText, 1, cMaxBlockPrefix));
  // Nur Leerraum ist kein Präfix.
  if Trim(Result) = '' then
  begin
    Result := '';
  end;
end;

{ TAtlasTypingSettings }

class procedure TAtlasTypingSettings.Exchange(var AValues: TAtlasTypingValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('SuggestionsLearned', AValues.SuggestionsLearned);
  AIo.Flag('ContinueComments', AValues.ContinueComments);
  AIo.Flag('ContinueCommentsLineComments', AValues.ContinueCommentsLineComments);
  AIo.Flag('ContinueCommentsLists', AValues.ContinueCommentsLists);
  AIo.Text('ContinueCommentsBlockPrefix', AValues.ContinueCommentsBlockPrefix);
  AIo.Text('CompleteStatementBeginEnd', AValues.CompleteStatementBeginEnd);
  AIo.Text('CompleteStatementTryKind', AValues.CompleteStatementTryKind);
  AIo.Flag('CompleteStatementMethodBody', AValues.CompleteStatementMethodBody);
  AIo.Text('PasteAsObjectKind', AValues.PasteAsObjectKind);
  AIo.Flag('ContinuePattern', AValues.ContinuePattern);
  AIo.Number('ContinuePatternMinLines', AValues.ContinuePatternMinLines);
  AIo.Flag('ToggleBlockCommentOwnLines', AValues.ToggleBlockCommentOwnLines);
  AIo.Flag('NewLineAroundStatementAware', AValues.NewLineAroundStatementAware);
end;

class procedure TAtlasTypingSettings.Normalize(var AValues: TAtlasTypingValues);
begin
  AValues.ContinuePatternMinLines := EnsureRange(AValues.ContinuePatternMinLines, cMinPatternLines, cMaxPatternLines);
  AValues.ContinueCommentsBlockPrefix := NormalizedBlockPrefix(AValues.ContinueCommentsBlockPrefix);
  AValues.CompleteStatementBeginEnd := Choice(AValues.CompleteStatementBeginEnd, [cBeginEndMultiLine, cBeginEndAlways,
    cBeginEndNever]);
  AValues.CompleteStatementTryKind := Choice(AValues.CompleteStatementTryKind, [cTryKindFinally, cTryKindExcept,
    cTryKindAsk]);
  AValues.PasteAsObjectKind := Choice(AValues.PasteAsObjectKind, [cPasteAsRecord, cPasteAsClass]);
end;

end.
