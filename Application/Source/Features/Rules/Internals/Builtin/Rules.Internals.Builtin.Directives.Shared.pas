/// <summary>Gemeinsame Teile der Regeln für Direktiven.</summary>
/// <remarks>
/// Gemeinsame Teile der Direktiven-Regeln aus Rules.Internals.Builtin.Directives (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Directives.Shared;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TDirectivesText = (ConditionalTitle, FixTypo, AddEndif, NoIf, RemoveExtra, NoSymbol, BadSymbol, BadAlign,
    UnknownDirectiveGuess, UnknownDirectiveCode, UnknownWarningGuess, UnknownWarning, NeverClosed, AfterElse,
    PopWithoutPush, PushWithoutPop, TypoTitle, UnknownMeant, ReplaceWith, UnknownDirective, WarningsOff, HintsOff,
    RangeOff, OverflowOff, WarningOff, OffTitle, Restore, DirectiveTitle, ResourceMissing, IncludeMissing,
    RecursiveInclude, MessageWarn, MessageHint, WeakDeny, PackageOnly, ObjTypeName, BadCodepage);

const
  cTexts: array[TDirectivesText] of TAtlasText = (
    (De: 'Bedingte Direktiven unvollständig oder unbekannt'; En: 'Conditional directives incomplete or unknown'),
    (De: 'Tippfehler korrigieren: %s'; En: 'Fix typo: %s'),
    (De: '{$ENDIF} nach Zeile %d ergänzen'; En: 'Add {$ENDIF} after line %d'),
    (De: '{$%s} ohne passendes {$IF…} (wie E2279).'; En: '{$%s} without matching {$IF…} (like E2279).'),
    (De: 'Überzähliges {$%s} entfernen'; En: 'Remove superfluous {$%s}'),
    (De: '{$%s} ohne Symbol (wie E2173).'; En: '{$%s} without symbol (like E2173).'),
    (De: '%s ist kein gültiges Symbol für {$%s} (wie E2173).'; En: '%s is not a valid symbol for {$%s} (like E2173).'),
    (De: 'Ungültiger Wert %s für {$ALIGN}; erlaubt sind ON, OFF, 1, 2, 4, 8 und 16 (wie E2573).';
     En: 'Invalid value %s for {$ALIGN}; ON, OFF, 1, 2, 4, 8 and 16 are allowed (like E2573).'),
    (De: 'Unbekannte Direktive {$%s}; gemeint ist wohl {$%s} (wie %s).';
     En: 'Unknown directive {$%s}; probably {$%s} is meant (like %s).'),
    (De: 'Unbekannte Direktive {$%s} (wie %s).'; En: 'Unknown directive {$%s} (like %s).'),
    (De: 'Unbekannte Warnung %s in {$WARN}; gemeint ist wohl %s (wie %s).';
     En: 'Unknown warning %s in {$WARN}; probably %s is meant (like %s).'),
    (De: 'Unbekannte Warnung %s in {$WARN} (wie %s).'; En: 'Unknown warning %s in {$WARN} (like %s).'),
    (De: '%s wird nie geschlossen; der Rest der Datei hängt an %s (wie %s).';
     En: '%s is never closed; the rest of the file depends on %s (like %s).'),
    (De: '{$%s} nach {$ELSE} von %s aus Zeile %d (wie E2279).';
     En: '{$%s} after {$ELSE} of %s from line %d (like E2279).'),
    (De: '{$POPOPT} ohne vorheriges {$PUSHOPT} (wie W1078).';
     En: '{$POPOPT} without preceding {$PUSHOPT} (like W1078).'),
    (De: '{$PUSHOPT} ohne passendes {$POPOPT} (wie W1079).'; En: '{$PUSHOPT} without matching {$POPOPT} (like W1079).'),
    (De: 'Unbekannte Direktive (Tippfehler)'; En: 'Unknown directive (typo)'),
    (De: 'Unbekannte Direktive %s; gemeint ist %s (wie E2070).'; En: 'Unknown directive %s; %s is meant (like E2070).'),
    (De: 'Durch %s ersetzen'; En: 'Replace with %s'),
    (De: 'Unbekannte Direktive %s (wie E2070).'; En: 'Unknown directive %s (like E2070).'),
    (De: 'WARNINGS bleibt bis zum Ende der Unit aus; alle späteren Warnungen fehlen.';
     En: 'WARNINGS stays off until the end of the unit; all later warnings are missing.'),
    (De: 'HINTS bleibt bis zum Ende der Unit aus; alle späteren Hinweise fehlen.';
     En: 'HINTS stays off until the end of the unit; all later hints are missing.'),
    (De: 'Die Bereichsprüfung bleibt bis zum Ende der Unit aus; Überschreitungen fallen nicht mehr auf.';
     En: 'Range checking stays off until the end of the unit; out-of-range values go unnoticed.'),
    (De: 'Die Überlaufprüfung bleibt bis zum Ende der Unit aus; Überläufe fallen nicht mehr auf.';
     En: 'Overflow checking stays off until the end of the unit; overflows go unnoticed.'),
    (De: 'Die Warnung %s bleibt bis zum Ende der Unit aus.'; En: 'The warning %s stays off until the end of the unit.'),
    (De: 'Compiler-Warnungen oder Prüfungen bis zum Ende der Unit abgeschaltet';
     En: 'Compiler warnings or checks switched off until the end of the unit'),
    (De: 'Nach dem nächsten Block wiederherstellen'; En: 'Restore after the next block'),
    (De: 'Compileranweisung ungültig oder Datei aus {$I}/{$R} fehlt';
     En: 'Compiler directive invalid or file from {$I}/{$R} missing'),
    (De: 'Ressourcendatei %s nicht gefunden (wie E1026).'; En: 'Resource file %s not found (like E1026).'),
    (De: 'Include-Datei %s nicht gefunden (wie F1026).'; En: 'Include file %s not found (like F1026).'),
    (De: 'Rekursive Include-Datei: %s (wie E2245).'; En: 'Recursive include file: %s (like E2245).'),
    (De: '{$MESSAGE WARN}: %s (wie W1054).'; En: '{$MESSAGE WARN}: %s (like W1054).'),
    (De: '{$MESSAGE HINT}: %s (wie H1054).'; En: '{$MESSAGE HINT}: %s (like H1054).'),
    (De: '{$WEAKPACKAGEUNIT ON} und {$DENYPACKAGEUNIT ON} schließen sich aus (wie E2222).';
     En: '{$WEAKPACKAGEUNIT ON} and {$DENYPACKAGEUNIT ON} exclude each other (like E2222).'),
    (De: '{$%s} ist nur in einem Package (.dpk) erlaubt, nicht in einer Unit (wie E2224).';
     En: '{$%s} is only allowed in a package (.dpk), not in a unit (like E2224).'),
    (De: '{$OBJTYPENAME} gilt nicht für den Alias %s; erlaubt sind nur globale Typen, die kein Alias sind (wie E2560).';
     En: '{$OBJTYPENAME} does not apply to the alias %s; only global types that are not aliases are allowed (like ' +
      'E2560).'),
    (De: '%s ist keine Codepage für {$CODEPAGE} (wie E1030).';
     En: '%s is not a codepage for {$CODEPAGE} (like E1030).'));

{$SCOPEDENUMS OFF}

/// <summary>Kommt ein Bezeichner vor, der mit FPC beginnt (FPC, FPC_FULLVERSION)?</summary>
function MentionsFpc(const AText: string): Boolean;

/// <summary>Ersatz in der Schreibweise des Originals: groß bleibt groß, sonst klein.</summary>
function LikeOriginal(const AOriginal, AReplacement: string): string;

/// <summary>Steht ANode in einem Zweig, dessen Bedingung FPC abfragt (Offsets AFpc)?</summary>
function InFpcBranch(const AFpc: TArray<Integer>; ANode: TSyntaxNode): Boolean;

implementation

uses
  System.StrUtils;

/// <summary>Kommt ein Bezeichner vor, der mit FPC beginnt (FPC, FPC_FULLVERSION)?</summary>
function MentionsFpc(const AText: string): Boolean;
var
  mIndex, mStart: Integer;
begin
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    if CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '_']) then
    begin
      mStart := mIndex;
      while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
      begin
        Inc(mIndex);
      end;
      if StartsText('FPC', Copy(AText, mStart, mIndex - mStart)) then
      begin
        Exit(True);
      end;
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
  Result := False;
end;

/// <summary>Ersatz in der Schreibweise des Originals: groß bleibt groß, sonst klein.</summary>
function LikeOriginal(const AOriginal, AReplacement: string): string;
begin
  if AOriginal = UpperCase(AOriginal) then
  begin
    Result := UpperCase(AReplacement);
  end
  else
  begin
    Result := LowerCase(AReplacement);
  end;
end;

/// <summary>Steht ANode in einem Zweig, dessen Bedingung FPC abfragt (Offsets AFpc)?</summary>
function InFpcBranch(const AFpc: TArray<Integer>; ANode: TSyntaxNode): Boolean;
var
  mOffset: Integer;
begin
  for mOffset in AFpc do
  begin
    if mOffset = ANode.StartOffset then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Directives.Shared', cTexts);

end.
