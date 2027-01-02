/// <summary>Gemeinsame Texte und Hilfen der Unicode-Regeln.</summary>
/// <remarks>
/// Texte der Regeln unter Rules.Internals.Builtin.Unicode in beiden Sprachen (angemeldet werden sie dort), das Lesen
/// einer Datei neben der Unit und der Code eines Zeichens samt Ersatzpaaren.
/// </remarks>
unit Rules.Internals.Builtin.Unicode.Shared;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TUnicodeText = (CharCount, RemoveChar, RemoveInForm, InFormFile, BidiTitle, Bidi, InvisibleTitle, Invisible,
    ControlTitle, InvalidUtf8, ControlPrefix, Control, InvalidUtf8Form, RejectedTitle, ReplaceWithString,
    ReplaceWithQuoted, CharNotAllowed, Utf32, ConfusableTitle, ReplaceLatin, Confusable, MixedScripts, NonAscii,
    ReplaceWith, ReplaceInForm, Typographic, DoubleQuotes);

const
  cTexts: array[TUnicodeText] of TAtlasText = (
    (De: '%d Zeichen %s'; En: '%d characters %s'),
    (De: 'Zeichen entfernen'; En: 'Remove character'),
    (De: 'In der Formulardatei entfernen'; En: 'Remove in the form file'),
    (De: 'Formulardatei, Zeile %d%s: %s %s'; En: 'Form file, line %d%s: %s %s'),
    (De: 'Bidirektionale Steuerzeichen können Code anders anzeigen, als er kompiliert wird (Trojan Source)';
     En: 'Bidirectional control characters can display code differently from how it is compiled (Trojan Source)'),
    (De: 'Bidirektionales Steuerzeichen, Anzeige und Bedeutung können abweichen (Trojan Source):';
     En: 'Bidirectional control character, display and meaning can differ (Trojan Source):'),
    (De: 'Unsichtbare oder Nullbreiten-Zeichen im Quelltext'; En: 'Invisible or zero-width characters in the source'),
    (De: 'Unsichtbares Zeichen'; En: 'Invisible character'),
    (De: 'NUL- und Steuerzeichen oder ungültige UTF-8-Bytes im Quelltext und in der Formulardatei';
     En: 'NUL and control characters or invalid UTF-8 bytes in the source and in the form file'),
    (De: 'Ungültiges UTF-8-Byte $%s (Byte %d der Datei)'; En: 'Invalid UTF-8 byte $%s (byte %d of the file)'),
    (De: 'Steuerzeichen oder ungültiges Byte '; En: 'Control character or invalid byte '),
    (De: 'Steuerzeichen oder ungültiges Byte'; En: 'Control character or invalid byte'),
    (De: 'Formulardatei, Zeile %d, Spalte %d: ungültiges UTF-8-Byte $%s';
     En: 'Form file, line %d, column %d: invalid UTF-8 byte $%s'),
    (De: 'Datei in UTF-32 oder Zeichen im Code, die der Compiler nicht annimmt (wie F2438, E2038)';
     En: 'File in UTF-32 or characters in the code that the compiler does not accept (like F2438, E2038)'),
    (De: 'Durch den String %s ersetzen'; En: 'Replace with the string %s'),
    (De: 'Durch "%s" ersetzen'; En: 'Replace with "%s"'),
    (De: 'Zeichen ''%s'' (#$%s) ist im Quelltext nicht erlaubt (wie E2038).';
     En: 'Character ''%s'' (#$%s) is not allowed in the source (like E2038).'),
    (De: 'Die Datei ist UTF-32 kodiert; der Compiler liest nur UTF-8, UTF-16 und ANSI (wie F2438). In UTF-8 mit BOM ' +
      'speichern.';
     En: 'The file is UTF-32 encoded; the compiler reads only UTF-8, UTF-16 and ANSI (like F2438). Save it in UTF-8 ' +
      'with BOM.'),
    (De: 'Bezeichner mit Zeichen aus mehreren Schriften oder Nicht-ASCII-Zeichen (Verwechslungsgefahr)';
     En: 'Identifier with characters from several scripts or non-ASCII characters (risk of confusion)'),
    (De: 'Durch "%s" mit lateinischen Zeichen ersetzen'; En: 'Replace with "%s" in Latin characters'),
    (De: 'Bezeichner "%s" enthält Zeichen, die lateinischen gleichen; Verwechslung mit "%s" möglich';
     En: 'Identifier "%s" contains characters resembling Latin ones; confusion with "%s" possible'),
    (De: 'Bezeichner "%s" mischt Schriften'; En: 'Identifier "%s" mixes scripts'),
    (De: 'Bezeichner "%s" enthält Nicht-ASCII-Zeichen'; En: 'Identifier "%s" contains non-ASCII characters'),
    (De: 'Durch %s ersetzen'; En: 'Replace with %s'),
    (De: 'In der Formulardatei durch %s ersetzen'; En: 'Replace with %s in the form file'),
    (De: 'Typografische Anführungszeichen sind im Quelltext nicht erlaubt (wie E2038).';
     En: 'Typographic quotation marks are not allowed in the source (like E2038).'),
    (De: 'Doppelte Anführungszeichen sind im Quelltext nicht erlaubt, Strings stehen in '' (wie E2038).';
     En: 'Double quotation marks are not allowed in the source, strings are enclosed in '' (like E2038).'));

{$SCOPEDENUMS OFF}

/// <summary>Bytes der Datei AFileName (neben der Unit) über ReadFile; False, wenn sie nicht lesbar ist.</summary>
function ReadBytes(const AContext: TRuleContext; const AFileName: string; out ABytes: TBytes): Boolean;

/// <summary>Code des Zeichens an AIndex (ab 1), Ersatzpaare zusammengefasst; ASize = 1 oder 2.</summary>
function CodeAt(const AText: string; AIndex: Integer; out ASize: Integer): Integer;

implementation

/// <summary>Bytes der Datei AFileName (neben der Unit) über ReadFile; False, wenn sie nicht lesbar ist.</summary>
function ReadBytes(const AContext: TRuleContext; const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  Result := (AFileName <> '') and Assigned(AContext.ReadFile) and
    AContext.ReadFile(ExtractFileName(StringReplace(AFileName, '/', '\', [rfReplaceAll])), ABytes);
end;

/// <summary>Code des Zeichens an AIndex (ab 1), Ersatzpaare zusammengefasst; ASize = 1 oder 2.</summary>
function CodeAt(const AText: string; AIndex: Integer; out ASize: Integer): Integer;
var
  mTrail: Integer;
begin
  Result := Ord(AText[AIndex]);
  ASize := 1;
  if (Result < $D800) or (Result > $DBFF) or (AIndex >= Length(AText)) then
  begin
    Exit;
  end;
  mTrail := Ord(AText[AIndex + 1]);
  if (mTrail < $DC00) or (mTrail > $DFFF) then
  begin
    Exit;
  end;
  Result := $10000 + ((Result - $D800) shl 10) + (mTrail - $DC00);
  ASize := 2;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Unicode.Shared', cTexts);

end.
