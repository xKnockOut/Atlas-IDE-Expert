/// <summary>CSV (gemeinsam für Server und Plugin, z. B. die Ausgabe von Abfragen und der Export des Fensters „Atlas
/// Components“, #3886): Ein Feld mit Trenner, Anführungszeichen oder Zeilenumbruch steht in Anführungszeichen, innere
/// Anführungszeichen doppelt. Ohne Angabe ist der Trenner das Semikolon; Separator wählt ihn aus Einstellung und
/// Listentrennzeichen des Systems.</summary>
unit Atlas.Text.Csv;

interface

type
  TTextCsv = class
  public const
    /// <summary>Vorgabe-Trenner (Listentrennzeichen im deutschen Windows).</summary>
    cDefaultSeparator = ';';
    /// <summary>Schreibweise des Tabulators in Einstellungen.</summary>
    cTabName = '\t';
  public
    /// <summary>AText als Feld einer CSV-Zeile mit Semikolon als Trenner.</summary>
    class function Cell(const AText: string): string; overload; static;
    /// <summary>AText als Feld einer CSV-Zeile mit dem Trenner ASeparator.</summary>
    class function Cell(const AText: string; ASeparator: Char): string; overload; static;
    /// <summary>Felder als eine CSV-Zeile (ohne Zeilenende), jedes nach Cell maskiert.</summary>
    class function Row(const ACells: TArray<string>; ASeparator: Char): string; static;
    /// <summary>Gespeicherter Trenner, bereinigt: ein Zeichen (außer Anführungszeichen und Zeilenumbruch) oder \t;
    /// sonst '' (Vorgabe).</summary>
    class function NormalizedSeparator(const AText: string): string; static;
    /// <summary>Trenner aus der Einstellung ASetting (NormalizedSeparator); ohne Einstellung ASystem (das
    /// Listentrennzeichen des Systems), ohne beides das Semikolon.</summary>
    class function Separator(const ASetting: string; ASystem: Char): Char; static;
  end;

implementation

uses
  System.SysUtils;

const
  cTab = #9;
  cQuote = '"';

{ TTextCsv }

class function TTextCsv.Cell(const AText: string): string;
begin
  Result := Cell(AText, cDefaultSeparator);
end;

class function TTextCsv.Cell(const AText: string; ASeparator: Char): string;
begin
  if AText.Contains(string(ASeparator)) or AText.Contains(cQuote) or AText.Contains(#10) or AText.Contains(#13) then
  begin
    Result := cQuote + StringReplace(AText, cQuote, cQuote + cQuote, [rfReplaceAll]) + cQuote;
  end
  else
  begin
    Result := AText;
  end;
end;

class function TTextCsv.Row(const ACells: TArray<string>; ASeparator: Char): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := 0 to High(ACells) do
    begin
      if mIndex > 0 then
      begin
        mBuilder.Append(ASeparator);
      end;
      mBuilder.Append(Cell(ACells[mIndex], ASeparator));
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TTextCsv.NormalizedSeparator(const AText: string): string;
var
  mText: string;
begin
  Result := '';
  mText := Trim(AText);
  if SameText(mText, cTabName) then
  begin
    Result := cTabName;
  end
  else if (Length(mText) = 1) and (mText <> cQuote) then
  begin
    Result := mText;
  end;
end;

class function TTextCsv.Separator(const ASetting: string; ASystem: Char): Char;
var
  mSetting: string;
begin
  mSetting := NormalizedSeparator(ASetting);
  if mSetting = cTabName then
  begin
    Result := cTab;
  end
  else if mSetting <> '' then
  begin
    Result := mSetting[1];
  end
  else if (ASystem <> #0) and (ASystem <> cQuote) and (ASystem <> #10) and (ASystem <> #13) then
  begin
    Result := ASystem;
  end
  else
  begin
    Result := cDefaultSeparator;
  end;
end;

end.
