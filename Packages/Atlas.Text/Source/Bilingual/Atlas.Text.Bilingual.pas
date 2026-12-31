/// <summary>Ein fester Text in beiden Sprachen und seine Prüfung auf Übersetzungsfehler.</summary>
/// <remarks>
/// Grundtyp aller Texttabellen mit De und En: Die Tabellen des Servers (TAtlasText in
/// Atlas.Common.Localization.Texts), des Plugins (TAtlasUiText in Atlas.Plugin.Localization.Language) und von
/// Atlas.Text selbst sind Arrays dieses Typs. Er kennt keine aktuelle Sprache: Wer ihn liest, sagt, ob Englisch
/// gewünscht ist. Server und Plugin ergänzen in ihrer Unit einen Record-Helfer, der die eigene aktuelle Sprache
/// einsetzt.</remarks>
unit Atlas.Text.Bilingual;

interface

uses
  Atlas.Text.TestSeam;

type
  /// <summary>Ein Text in beiden Sprachen; Eintrag einer Texttabelle.</summary>
  TBilingualText = record
    /// <summary>Deutscher Text.</summary>
    De: string;
    /// <summary>Englischer Text.</summary>
    En: string;
    /// <summary>En bei AEnglish, sonst De.</summary>
    function Pick(AEnglish: Boolean): string;
    /// <summary>Text wie Pick mit Platzhaltern wie Format.</summary>
    function PickFmt(AEnglish: Boolean; const AArgs: array of const): string;
    /// <summary>Sind beide Texte da und haben sie dieselben Platzhalter? Sonst ist die Übersetzung falsch.</summary>
    function IsComplete: Boolean;
    /// <summary>Platzhalter von Format in AFormat als vergleichbarer Text (für Tests), z. B. "0:s 1:d" (nach Argument
    /// geordnet, doppelte einmal); '' ohne Platzhalter.</summary>
    [TestSeam]
    class function Placeholders(const AFormat: string): string; static;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.Text.Chars;

// Liest den Platzhalter, der an AIndex (hinter dem %) beginnt, als "n:typ" nach AItem und setzt AIndex hinter den
// Typbuchstaben. Ein Index "n:" setzt das Argument, sonst zählt Format weiter. False am Textende.
function ReadPlaceholder(const AFormat: string; var AIndex, AArgument: Integer; out AItem: string): Boolean;
var
  mStart: Integer;
begin
  AItem := '';
  mStart := AIndex;
  AIndex := TTextChars.RunEnd(AFormat, AIndex, ['0'..'9']);
  if (AIndex <= Length(AFormat)) and (AIndex > mStart) and (AFormat[AIndex] = ':') then
  begin
    AArgument := StrToInt(Copy(AFormat, mStart, AIndex - mStart));
    Inc(AIndex);
  end
  else
  begin
    AIndex := mStart;
  end;
  // Breite und Genauigkeit überspringen.
  AIndex := TTextChars.RunEnd(AFormat, AIndex, ['-', '.', '0'..'9']);
  Result := AIndex <= Length(AFormat);
  if Result then
  begin
    AItem := Format('%d:%s', [AArgument, LowerCase(AFormat[AIndex])]);
    Inc(AArgument);
    Inc(AIndex);
  end;
end;

{ TBilingualText }

function TBilingualText.Pick(AEnglish: Boolean): string;
begin
  Result := De;
  if AEnglish then
  begin
    Result := En;
  end;
end;

function TBilingualText.PickFmt(AEnglish: Boolean; const AArgs: array of const): string;
begin
  Result := Format(Pick(AEnglish), AArgs);
end;

function TBilingualText.IsComplete: Boolean;
begin
  Result := (Trim(De) <> '') and (Trim(En) <> '') and (Placeholders(De) = Placeholders(En));
end;

class function TBilingualText.Placeholders(const AFormat: string): string;
var
  mFound: TStringList;
  mIndex, mArgument: Integer;
  mItem: string;
begin
  mFound := TStringList.Create;
  try
    // Geordnet und ohne Doppelte, unabhängig vom Gebietsschema.
    mFound.UseLocale := False;
    mFound.CaseSensitive := True;
    mFound.Duplicates := dupIgnore;
    mFound.Sorted := True;
    mIndex := 1;
    mArgument := 0;
    while mIndex <= Length(AFormat) do
    begin
      if AFormat[mIndex] <> '%' then
      begin
        Inc(mIndex);
        Continue;
      end;
      Inc(mIndex);
      if (mIndex <= Length(AFormat)) and (AFormat[mIndex] = '%') then
      begin
        Inc(mIndex);
        Continue;
      end;
      if not ReadPlaceholder(AFormat, mIndex, mArgument, mItem) then
      begin
        Break;
      end;
      mFound.Add(mItem);
    end;
    mFound.Delimiter := ' ';
    Result := mFound.DelimitedText;
  finally
    mFound.Free;
  end;
end;

end.
