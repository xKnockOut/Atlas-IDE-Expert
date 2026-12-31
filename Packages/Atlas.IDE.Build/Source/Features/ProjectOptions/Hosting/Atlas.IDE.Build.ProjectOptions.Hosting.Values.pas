/// <summary>Werteart einer Projektoption ohne Open Tools API und VCL: Eingabe normalisieren und prüfen.</summary>
/// <remarks>
/// Projektoptionen bearbeiten (#3875), Kern ohne Open Tools API und ohne VCL: Werteart einer Option (Ja/Nein,
/// Aufzählung, Liste, Pfad, Text), Eingabe normalisieren und prüfen. Die Oberfläche wählt danach den Editor; die
/// Texte der Meldungen stehen in Hosting.Texts, der Kern liefert nur die erlaubten Werte.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Values;

interface

uses
  System.SysUtils,
  System.StrUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Art des Werts einer Option, bestimmt den Editor der Zelle.</summary>
  TAtlasOptionValueKind = (Text, YesNo, Choice, List, Path);
  {$SCOPEDENUMS OFF}

  TAtlasProjectOptionValues = class
  public
    /// <summary>Werteart: bekannte Aufzählung (auch Warnungsoptionen true/false/error) → Choice; Wert
    /// true/false → YesNo; Name auf Path/Output/Dir oder DCC_UnitSearchPath → Path; Liste → List; sonst Text.</summary>
    class function KindOf(const AName: string; AIsList: Boolean; const ASample: string): TAtlasOptionValueKind;
      static;
    /// <summary>Erlaubte Werte einer bekannten Aufzählung; leer, wenn die Option keine ist.</summary>
    class function Choices(const AName: string): TArray<string>; static;
    /// <summary>YesNo → 'true'/'false'; List und Path: Einträge getrimmt, leere weg, mit ';'; Choice getrimmt;
    /// Text unverändert. Leere Eingabe bleibt ''. Mit AName nimmt Choice die Schreibweise der Tabelle
    /// (ERROR → error, release → Release).</summary>
    class function Normalize(AKind: TAtlasOptionValueKind; const AText: string; const AName: string): string;
      overload; static;
    /// <summary>Wie Normalize mit leerem Namen: Choice bleibt nur getrimmt.</summary>
    class function Normalize(AKind: TAtlasOptionValueKind; const AText: string): string; overload; static;
    /// <summary>Eingabe prüfen; leer ist immer gültig (setzt '' auf der Ebene). Bei Fehler enthält AError die
    /// erlaubten Werte, durch „; “ getrennt; die Oberfläche baut daraus die Meldung.</summary>
    class function Validate(AKind: TAtlasOptionValueKind; const AName, AText: string; out AError: string): Boolean;
      static;
  end;

implementation

const
  cTrue = 'true';
  cFalse = 'false';
  cWarningPrefix = 'DCC_';
  /// <summary>Aufzählungen mit festen Werten; die Werte je Option durch ';' getrennt.</summary>
  cChoiceNames: array[0..3] of string = ('DCC_Alignment', 'BT_BuildType', 'DCC_DebugInformation', 'DCC_MapFile');
  cChoiceValues: array[0..3] of string = ('1;2;4;8;16', 'Debug;Release', '0;1;2', '0;1;2;3');

/// <summary>Warnungsoption der .dproj: DCC_ und danach nur Großbuchstaben, Ziffern und '_'
/// mit mindestens einem '_' im Rest (DCC_SYMBOL_PLATFORM, DCC_IMPLICIT_STRING_CAST); einbuchstabige Schalter wie
/// DCC_E oder DCC_N sind Ja/Nein. Die Warnungsoption kennt neben true/false auch error.</summary>
function IsWarningOption(const AName: string): Boolean;
var
  mIndex: Integer;
  mHasLetter: Boolean;
begin
  Result := (Length(AName) > Length(cWarningPrefix)) and StartsStr(cWarningPrefix, AName);
  mHasLetter := False;
  for mIndex := Length(cWarningPrefix) + 1 to Length(AName) do
  begin
    if CharInSet(AName[mIndex], ['A'..'Z']) then
    begin
      mHasLetter := True;
    end
    else if not CharInSet(AName[mIndex], ['0'..'9', '_']) then
    begin
      Result := False;
    end;
  end;
  Result := Result and mHasLetter and (Pos('_', Copy(AName, Length(cWarningPrefix) + 1, MaxInt)) > 0);
end;

/// <summary>Aufzählungen der .dproj mit festen Werten.</summary>
function ChoiceTable(const AName: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  if IsWarningOption(AName) then
  begin
    Result := TArray<string>.Create('true', 'false', 'error');
    Exit;
  end;
  mIndex := IndexText(AName, cChoiceNames);
  if mIndex >= 0 then
  begin
    Result := cChoiceValues[mIndex].Split([';']);
  end;
end;

function IsYes(const AText: string): Boolean;
begin
  Result := SameText(AText, cTrue) or SameText(AText, 'ja') or SameText(AText, 'yes');
end;

function IsNo(const AText: string): Boolean;
begin
  Result := SameText(AText, cFalse) or SameText(AText, 'nein') or SameText(AText, 'no');
end;

function EndsWithText(const AText, ASuffix: string): Boolean;
begin
  Result := (Length(AText) >= Length(ASuffix))
    and SameText(Copy(AText, Length(AText) - Length(ASuffix) + 1, Length(ASuffix)), ASuffix);
end;

{ TAtlasProjectOptionValues }

class function TAtlasProjectOptionValues.Choices(const AName: string): TArray<string>;
begin
  Result := ChoiceTable(AName);
end;

class function TAtlasProjectOptionValues.KindOf(const AName: string; AIsList: Boolean;
  const ASample: string): TAtlasOptionValueKind;
begin
  if Length(ChoiceTable(AName)) > 0 then
  begin
    Exit(TAtlasOptionValueKind.Choice);
  end;
  // Ja/Nein nur am Beispielwert erkennbar: Ist die Zelle leer, bleibt die Option Text (freie Eingabe).
  if SameText(ASample.Trim, cTrue) or SameText(ASample.Trim, cFalse) then
  begin
    Exit(TAtlasOptionValueKind.YesNo);
  end;
  if EndsWithText(AName, 'Path') or EndsWithText(AName, 'Output') or EndsWithText(AName, 'Dir')
    or SameText(AName, 'DCC_UnitSearchPath') then
  begin
    Exit(TAtlasOptionValueKind.Path);
  end;
  if AIsList then
  begin
    Exit(TAtlasOptionValueKind.List);
  end;
  Result := TAtlasOptionValueKind.Text;
end;

function NormalizeList(const AText: string): string;
var
  mPart, mItem: string;
  mItems: TArray<string>;
begin
  mItems := nil;
  for mPart in AText.Split([';']) do
  begin
    mItem := mPart.Trim;
    if mItem <> '' then
    begin
      mItems := mItems + [mItem];
    end;
  end;
  Result := string.Join(';', mItems);
end;

class function TAtlasProjectOptionValues.Normalize(AKind: TAtlasOptionValueKind; const AText: string): string;
begin
  Result := Normalize(AKind, AText, '');
end;

class function TAtlasProjectOptionValues.Normalize(AKind: TAtlasOptionValueKind; const AText: string;
  const AName: string): string;
var
  mChoice: string;
begin
  Result := AText;
  case AKind of
    TAtlasOptionValueKind.Text:
      Result := AText;
    TAtlasOptionValueKind.YesNo:
      begin
        Result := AText.Trim;
        if IsYes(Result) then
        begin
          Result := cTrue;
        end
        else if IsNo(Result) then
        begin
          Result := cFalse;
        end;
      end;
    TAtlasOptionValueKind.Choice:
      begin
        Result := AText.Trim;
        for mChoice in ChoiceTable(AName) do
        begin
          if SameText(mChoice, Result) then
          begin
            Result := mChoice;
          end;
        end;
      end;
    TAtlasOptionValueKind.List:
      Result := NormalizeList(AText);
    // Ein einzelner Pfad (…Output, …Dir) enthält kein ';' und bleibt bis auf Leerraum gleich; nur Suchpfade mit
    // mehreren Einträgen werden wie eine Liste aufgeräumt.
    TAtlasOptionValueKind.Path:
      if AText.Contains(';') then
      begin
        Result := NormalizeList(AText);
      end
      else
      begin
        Result := AText.Trim;
      end;
  end;
end;

class function TAtlasProjectOptionValues.Validate(AKind: TAtlasOptionValueKind; const AName, AText: string;
  out AError: string): Boolean;
var
  mText, mChoice: string;
  mChoices: TArray<string>;
begin
  AError := '';
  mText := AText.Trim;
  Result := True;
  if mText = '' then
  begin
    Exit;
  end;
  case AKind of
    TAtlasOptionValueKind.YesNo:
      begin
        Result := IsYes(mText) or IsNo(mText);
        if not Result then
        begin
          AError := cTrue + '; ' + cFalse;
        end;
      end;
    TAtlasOptionValueKind.Choice:
      begin
        mChoices := ChoiceTable(AName);
        Result := Length(mChoices) = 0;
        for mChoice in mChoices do
        begin
          if SameText(mChoice, mText) then
          begin
            Result := True;
          end;
        end;
        if not Result then
        begin
          AError := string.Join('; ', mChoices);
        end;
      end;
    TAtlasOptionValueKind.Text, TAtlasOptionValueKind.List, TAtlasOptionValueKind.Path:
      Result := True;
  end;
end;

end.
