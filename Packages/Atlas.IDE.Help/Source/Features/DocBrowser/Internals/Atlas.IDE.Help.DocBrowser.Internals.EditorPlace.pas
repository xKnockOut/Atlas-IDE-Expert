/// <summary>Ordnet eine Stelle im Editor einer Seite des Fensters „Atlas-Doku“ zu, ohne den Server zu fragen.</summary>
/// <remarks>
/// „Mit Editor verknüpfen“ im Fenster „Atlas-Doku“ (#2430): ordnet die Stelle im Editor einer Seite zu, ohne den
/// Server zu fragen. Im implementation-Teil zählt der Kopf der Methode bzw. Routine über der Stelle
/// ("procedure TFoo.Bar" → TFoo.Bar), im interface-Teil die Deklaration in der Zeile (Mitglied eines Typs, Typ oder
/// Routine); sonst die Unit. Der Name der Unit steht in "unit X;", ohne ihn gilt der Dateiname.</remarks>
unit Atlas.IDE.Help.DocBrowser.Internals.EditorPlace;

interface

uses
  Atlas.IDE.Help.DocBrowser.Contract;

type
  TAtlasDocEditorPlace = class
  public
    /// <summary>Seite zur Zeile ALine (0-basiert) im Text ALines der Datei AFileName.</summary>
    class function AddressAt(const ALines: TArray<string>; ALine: Integer;
      const AFileName: string): TAtlasDocAddress; static;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  /// <summary>Kopf einer Routine bzw. Methode; Gruppe 1 ist der volle Name samt Typ.</summary>
  cRoutineHead = '^\s*(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\s+' +
    '([A-Za-z_]\w*(?:\s*<[^>]*>)?(?:\s*\.\s*[A-Za-z_]\w*(?:\s*<[^>]*>)?)*)';
  /// <summary>Mitglied in einer Typdeklaration.</summary>
  cMemberHead = '^\s*(?:class\s+)?(?:procedure|function|constructor|destructor|operator|property)\s+' +
    '([A-Za-z_]\w*)';
  /// <summary>Kopf eines Typs mit Rumpf; "= class;" und "= class of" sind keine.</summary>
  cTypeHead = '^\s*([A-Za-z_]\w*)(?:\s*<[^>]*>)?\s*=\s*(?:packed\s+)?' +
    '(?:class|record|interface|dispinterface|object)\b(?!\s*;)(?!\s+of\b)';
  cTypeEnd = '^\s*(end)\s*;';
  cUnitHead = '^\s*(?:unit|program|library|package)\s+([\w.]+)\s*;';
  cImplementation = '^\s*(implementation)\b';

function Matches(const AText, APattern: string; out AName: string): Boolean;
var
  mMatch: TMatch;
begin
  mMatch := TRegEx.Match(AText, APattern, [roIgnoreCase]);
  Result := mMatch.Success;
  AName := '';
  if Result then
  begin
    AName := mMatch.Groups[1].Value;
  end;
end;

/// <summary>Volle Namen ohne Typparameter und Leerraum: "TList<T> . Add" → "TList.Add".</summary>
function PlainName(const AName: string): string;
begin
  Result := TRegEx.Replace(AName, '<[^>]*>', '');
  Result := TRegEx.Replace(Result, '\s+', '');
end;

/// <summary>Pfad der Seite aus dem Kopf einer Methode: Typ und Mitglied (die letzten beiden Teile).</summary>
function MethodPath(const AName: string): string;
var
  mParts: TArray<string>;
begin
  mParts := PlainName(AName).Split(['.']);
  if Length(mParts) >= 2 then
  begin
    Result := mParts[High(mParts) - 1] + '.' + mParts[High(mParts)];
  end
  else
  begin
    Result := PlainName(AName);
  end;
end;

function UnitNameOf(const ALines: TArray<string>; const AFileName: string): string;
var
  mLine: string;
  mName: string;
begin
  for mLine in ALines do
  begin
    if Matches(mLine, cUnitHead, mName) then
    begin
      Exit(mName);
    end;
  end;
  Result := ChangeFileExt(ExtractFileName(AFileName.Replace('/', PathDelim)), '');
end;

function ImplementationLine(const ALines: TArray<string>): Integer;
var
  mIndex: Integer;
  mName: string;
begin
  for mIndex := 0 to High(ALines) do
  begin
    if Matches(ALines[mIndex], cImplementation, mName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := Length(ALines);
end;

/// <summary>Methode bzw. Routine, in deren Rumpf ALine liegt (Kopf darüber); '' ohne.</summary>
function BodyPath(const ALines: TArray<string>; ALine, AImplementation: Integer): string;
var
  mIndex: Integer;
  mName: string;
begin
  for mIndex := ALine downto AImplementation + 1 do
  begin
    if Matches(ALines[mIndex], cRoutineHead, mName) then
    begin
      Exit(MethodPath(mName));
    end;
  end;
  Result := '';
end;

/// <summary>Typ, in dessen Rumpf ALine liegt; '' ohne (dazwischen "end;" oder kein Kopf).</summary>
function EnclosingType(const ALines: TArray<string>; ALine: Integer): string;
var
  mIndex: Integer;
  mName: string;
begin
  for mIndex := ALine - 1 downto 0 do
  begin
    if Matches(ALines[mIndex], cTypeHead, mName) then
    begin
      Exit(mName);
    end;
    if Matches(ALines[mIndex], cTypeEnd, mName) then
    begin
      Exit('');
    end;
  end;
  Result := '';
end;

/// <summary>Deklaration in der Zeile ALine des interface-Teils; '' ohne.</summary>
function DeclarationPath(const ALines: TArray<string>; ALine: Integer): string;
var
  mName, mType: string;
begin
  Result := '';
  if Matches(ALines[ALine], cTypeHead, mName) then
  begin
    Exit(mName);
  end;
  mType := EnclosingType(ALines, ALine);
  if Matches(ALines[ALine], cMemberHead, mName) then
  begin
    if mType <> '' then
    begin
      Exit(mType + '.' + mName);
    end;
    Exit(mName);
  end;
  Result := mType;
end;

{ TAtlasDocEditorPlace }

class function TAtlasDocEditorPlace.AddressAt(const ALines: TArray<string>; ALine: Integer;
  const AFileName: string): TAtlasDocAddress;
var
  mImplementation: Integer;
  mPath: string;
begin
  Result := TAtlasDocAddress.Create(UnitNameOf(ALines, AFileName), '');
  if (ALine < 0) or (ALine > High(ALines)) then
  begin
    Exit;
  end;
  mImplementation := ImplementationLine(ALines);
  if ALine > mImplementation then
  begin
    mPath := BodyPath(ALines, ALine, mImplementation);
  end
  else
  begin
    mPath := DeclarationPath(ALines, ALine);
  end;
  Result.Path := mPath;
end;

end.
