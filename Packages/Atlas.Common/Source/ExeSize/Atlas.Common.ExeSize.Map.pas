/// <summary>Liest die Segmentliste der detaillierten Map-Datei zeilenweise und summiert die Größen je Unit und
/// Segmentklasse (#559).</summary>
/// <remarks>
/// Segmentliste der detaillierten Map-Datei (#559). Eine Zeile sieht so aus:
///   0001:00001000 00000620 C=CODE     S=.text    G=(none)   M=System   ACBP=A9
/// Die Länge steht hexadezimal hinter der Adresse, die Klasse hinter „C=“, die Unit hinter „M=“. Module, die keine
/// Unit sind (Objekt-, Ressourcen- und Bibliotheksdateien), zählen zusammen als eigener Eintrag. Die Datei kann
/// Dutzende MB groß sein: Add wird je Zeile aufgerufen, nichts wird als Ganzes gehalten.</remarks>
unit Atlas.Common.ExeSize.Map;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.ExeSize.Contract;

type
  TExeSizeMap = class
  private
    FUnits: TDictionary<string, TExeSizeUnit>;
    FSegments: Integer;
  public
    /// <summary>Leere Auswertung ohne Units; Add nimmt die Zeilen der Map-Datei einzeln auf.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Eine Zeile der Map; Zeilen, die keine Segmentzeile sind, bleiben unbeachtet.</summary>
    procedure Add(const ALine: string);
    /// <summary>Hat die Map eine Segmentliste (detailliert)?</summary>
    function Detailed: Boolean;
    /// <summary>Größen je Unit (Total gesetzt, Herkunft Unknown), ungeordnet.</summary>
    function Units: TArray<TExeSizeUnit>;
    /// <summary>Name der Sammelzeile für Module, die keine Unit sind.</summary>
    class function ObjectsName: string; static;
    /// <summary>Zerlegt eine Segmentzeile; False bei anderen Zeilen.</summary>
    class function ParseLine(const ALine: string; out AClass, AModule: string; out ALength: Int64): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Chars;

const
  cModuleMarker = ' M=';
  cEndMarker = ' ACBP=';
  cObjectExtensions: array[0..6] of string = ('.res', '.obj', '.o', '.lib', '.dcp', '.bpl', '.rsm');

function IsHex(const AText: string): Boolean;
var
  mIndex: Integer;
begin
  Result := AText <> '';
  for mIndex := 1 to Length(AText) do
  begin
    if TTextChars.HexDigitValue(AText[mIndex]) < 0 then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

function IsObjectModule(const AModule: string): Boolean;
var
  mExtension: string;
begin
  Result := (Pos('\', AModule) > 0) or (Pos('/', AModule) > 0);
  for mExtension in cObjectExtensions do
  begin
    Result := Result or EndsText(mExtension, AModule);
  end;
end;

{ TExeSizeMap }

constructor TExeSizeMap.Create;
begin
  inherited Create;
  FUnits := TDictionary<string, TExeSizeUnit>.Create;
end;

destructor TExeSizeMap.Destroy;
begin
  FUnits.Free;
  inherited Destroy;
end;

class function TExeSizeMap.ObjectsName: string;
begin
  Result := '(*.obj, *.res, *.lib)';
end;

class function TExeSizeMap.ParseLine(const ALine: string; out AClass, AModule: string; out ALength: Int64): Boolean;
var
  mTokens: TArray<string>;
  mStart, mStop: Integer;
begin
  AClass := '';
  AModule := '';
  ALength := 0;
  // „0001:00001000 00000620 C=CODE …“: Adresse mit Doppelpunkt, die Länge in Hex, dann „C=“.
  mTokens := Trim(ALine).Split([' '], TStringSplitOptions.ExcludeEmpty);
  Result := (Length(mTokens) >= 3) and (Length(mTokens[0]) = 13) and (mTokens[0][5] = ':') and
    IsHex(Copy(mTokens[0], 1, 4)) and IsHex(Copy(mTokens[0], 6, 8)) and IsHex(mTokens[1]) and
    StartsStr('C=', mTokens[2]);
  if not Result then
  begin
    Exit;
  end;
  ALength := StrToInt64('$' + mTokens[1]);
  AClass := UpperCase(Copy(mTokens[2], 3, MaxInt));
  mStart := Pos(cModuleMarker, ALine);
  Result := mStart > 0;
  if Result then
  begin
    Inc(mStart, Length(cModuleMarker));
    mStop := PosEx(cEndMarker, ALine, mStart);
    if mStop = 0 then
    begin
      mStop := Length(ALine) + 1;
    end;
    AModule := Trim(Copy(ALine, mStart, mStop - mStart));
    Result := AModule <> '';
  end;
end;

procedure TExeSizeMap.Add(const ALine: string);
var
  mClass, mModule, mKey: string;
  mLength: Int64;
  mUnit: TExeSizeUnit;
begin
  if not ParseLine(ALine, mClass, mModule, mLength) then
  begin
    Exit;
  end;
  Inc(FSegments);
  if IsObjectModule(mModule) then
  begin
    mModule := ObjectsName;
  end;
  mKey := LowerCase(mModule);
  if not FUnits.TryGetValue(mKey, mUnit) then
  begin
    mUnit := Default(TExeSizeUnit);
    mUnit.Name := mModule;
    mUnit.Origin := TExeSizeOrigin.Unknown;
  end;
  if (mClass = 'CODE') or (mClass = 'ICODE') then
  begin
    Inc(mUnit.Code, mLength);
  end
  else if (mClass = 'BSS') or (mClass = 'UDATA') then
  begin
    Inc(mUnit.Bss, mLength);
  end
  else if mClass = 'TLS' then
  begin
    Inc(mUnit.Tls, mLength);
  end
  else
  begin
    Inc(mUnit.Data, mLength);
  end;
  mUnit.Total := mUnit.Code + mUnit.Data + mUnit.Bss + mUnit.Tls;
  FUnits.AddOrSetValue(mKey, mUnit);
end;

function TExeSizeMap.Detailed: Boolean;
begin
  Result := FSegments > 0;
end;

function TExeSizeMap.Units: TArray<TExeSizeUnit>;
begin
  Result := FUnits.Values.ToArray;
end;

end.
