/// <summary>Dateiformat in find_breaking_change: Kodierung, BOM und Zeilenenden beider Stände einer Datei.</summary>
/// <remarks>
/// Host-Rolle Core: Format für find_breaking_change (#4003), ohne Dateizugriff. Sagt, ob sich Kodierung, BOM oder
/// Zeilenenden zwischen dem Ausgangsstand und dem jetzigen geändert haben und ob die Suche diese Änderung für sich
/// zurücknehmen kann (Separable). Das geht nicht, wenn der Text des einen Stands in der Kodierung des anderen Zeichen
/// verlöre oder nur gemischte Zeilenenden dazukamen oder entfielen: Eine zusammengesetzte Datei hat einheitliche.
/// Reines ASCII sagt nichts über die Kodierung und bekommt die des anderen Stands, nur ohne BOM; Text ohne Umbruch
/// bekommt ebenso dessen Zeilenende.</remarks>
unit Core.BreakingChange.Format;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.FileEncoding;

type
  /// <summary>Formate einer Textdatei im Ausgangsstand und jetzt; Default = kein Unterschied.</summary>
  TBreakingChangeFormats = record
    /// <summary>Format im Ausgangsstand.</summary>
    Old: TFileFormat;
    /// <summary>Format jetzt.</summary>
    New: TFileFormat;
    /// <summary>Formate der Textdatei mit den Bytes AOld im Ausgangsstand und ANew jetzt. Ist einer der Stände ein
    /// binäres Formular, gibt es keinen Unterschied.</summary>
    class function Between(const AOld, ANew: TBytes): TBreakingChangeFormats; static;
    /// <summary>Format AFormat in der aktuellen Sprache, z. B. „UTF-8 mit BOM, CRLF“.</summary>
    class function Text(const AFormat: TFileFormat): string; static;
    /// <summary>Haben sich Kodierung, BOM oder Zeilenenden geändert?</summary>
    function Changed: Boolean;
    /// <summary>Lässt sich die Änderung für sich zurücknehmen, ohne dass die Zeilen AOldLines im neuen oder ANewLines
    /// im alten Format Zeichen verlieren?</summary>
    function Separable(const AOldLines, ANewLines: TArray<string>): Boolean;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte eines Formats.</summary>
  TBreakingChangeFormatText = (Utf8, Utf8Bom, MixedLineBreaks);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte eines Formats.</summary>
  cTexts: array[TBreakingChangeFormatText] of TAtlasText = (
    (De: 'UTF-8 ohne BOM'; En: 'UTF-8 without BOM'),
    (De: 'UTF-8 mit BOM'; En: 'UTF-8 with BOM'),
    (De: 'gemischte Zeilenenden'; En: 'mixed line endings'));
  /// <summary>Namen der Zeilenenden.</summary>
  cLineBreaks: array[TLineBreakStyle] of string = ('CRLF', 'LF', 'CR');

/// <summary>Kodierung für reines ASCII neben einer Datei in AFormat: dieselbe, ein BOM hat ASCII aber nicht.</summary>
function PlainOf(const AFormat: TFileFormat): TFileEncodingKind;
begin
  Result := TFileEncodingKind.Utf8;
  if AFormat.Encoding = TFileEncodingKind.Ansi1252 then
  begin
    Result := AFormat.Encoding;
  end;
end;

/// <summary>Stehen die Zeilen ALines in einer Datei im Format AFormat unverändert? Nur ANSI kennt nicht jedes
/// Zeichen.</summary>
function Holds(const AFormat: TFileFormat; const ALines: TArray<string>): Boolean;
var
  mText: string;
  mFormat: TFileFormat;
begin
  Result := AFormat.Encoding <> TFileEncodingKind.Ansi1252;
  if not Result then
  begin
    mText := string.Join(#10, ALines);
    mFormat := AFormat;
    mFormat.LineBreak := TLineBreakStyle.LF;
    Result := TFileEncoding.Decode(TFileEncoding.Encode(mText, mFormat), mFormat) = mText;
  end;
end;

{ TBreakingChangeFormats }

class function TBreakingChangeFormats.Between(const AOld, ANew: TBytes): TBreakingChangeFormats;
var
  mOldText: string;
  mNewText: string;
  mMixed: Boolean;
begin
  Result := Default(TBreakingChangeFormats);
  if TFileEncoding.IsBinaryForm(AOld) or TFileEncoding.IsBinaryForm(ANew) then
  begin
    Exit;
  end;
  TFileEncoding.Decode(AOld, Result.Old);
  mNewText := TFileEncoding.Decode(ANew, Result.New, PlainOf(Result.Old));
  mOldText := TFileEncoding.Decode(AOld, Result.Old, PlainOf(Result.New));
  if Length(TTextLines.SplitLines(mOldText)) < 2 then
  begin
    Result.Old.LineBreak := Result.New.LineBreak;
  end;
  Result.New.LineBreak := TFileEncoding.DetectLineBreak(mNewText, mMixed, Result.Old.LineBreak);
end;

class function TBreakingChangeFormats.Text(const AFormat: TFileFormat): string;
begin
  case AFormat.Encoding of
    TFileEncodingKind.Utf8:
      Result := cTexts[TBreakingChangeFormatText.Utf8].Text;
    TFileEncodingKind.Utf8Bom:
      Result := cTexts[TBreakingChangeFormatText.Utf8Bom].Text;
    TFileEncodingKind.Utf16LE:
      Result := 'UTF-16 LE';
    TFileEncodingKind.Utf16BE:
      Result := 'UTF-16 BE';
  else
    Result := 'ANSI';
  end;
  if AFormat.MixedLineBreaks then
  begin
    Result := Result + ', ' + cTexts[TBreakingChangeFormatText.MixedLineBreaks].Text;
  end
  else
  begin
    Result := Result + ', ' + cLineBreaks[AFormat.LineBreak];
  end;
end;

function TBreakingChangeFormats.Changed: Boolean;
begin
  Result := (Old.Encoding <> New.Encoding) or (Old.LineBreak <> New.LineBreak) or
    (Old.MixedLineBreaks <> New.MixedLineBreaks);
end;

function TBreakingChangeFormats.Separable(const AOldLines, ANewLines: TArray<string>): Boolean;
begin
  Result := ((Old.Encoding <> New.Encoding) or (Old.LineBreak <> New.LineBreak)) and Holds(New, AOldLines) and
    Holds(Old, ANewLines);
end;

initialization
  TAtlasTextTables.Add('Core.BreakingChange.Format', cTexts);

end.
