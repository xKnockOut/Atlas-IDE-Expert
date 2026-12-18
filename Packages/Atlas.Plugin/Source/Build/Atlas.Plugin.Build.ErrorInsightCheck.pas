/// <summary>Fehler der Error Insight, die der Compiler nach einem Build ohne Fehler nicht bestätigt.</summary>
/// <remarks>
/// Fehler der eingebauten Error Insight, die der Compiler nicht bestätigt (#567), ohne VCL und Open Tools API.
/// Error Insight meldet oft Fehler, die der Compiler nicht hat: rote Wellenlinien bei erfolgreichem Build. Nach einem
/// Compile ohne Fehler gilt jeder Fehler der Error Insight in den Dateien des Projekts als „vom Compiler nicht
/// bestätigt“, es sei denn, der Compiler meldet an derselben Stelle (Datei und Zeile) ebenfalls einen Fehler. Meldet
/// der
/// Compiler Fehler, urteilt Atlas nicht: Er kennt dann nicht alle Dateien, die der Lauf erreicht hat, und ein Fehler
/// der
/// Error Insight kann echt sein.
/// </remarks>
unit Atlas.Plugin.Build.ErrorInsightCheck;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Insight;

type
  TAtlasErrorInsightCheck = class
  public
    /// <summary>Vergleich der Fehler der Error Insight (AErrors, alle Dateien des Projekts) mit den Meldungen des
    /// Compilers; ASucceeded: Ergebnis des Compilers.</summary>
    class function Compare(const AErrors: TArray<TAtlasInsightError>; const AMessages: TArray<TAtlasCompilerMessage>;
      ASucceeded: Boolean): TAtlasInsightVerdict; static;
    /// <summary>Gleiche Datei? Ohne Beachtung der Groß-/Kleinschreibung, / und \ gelten gleich.</summary>
    class function SameFile(const ALeft, ARight: string): Boolean; static;
    /// <summary>Datei mit Zeile als Name für Liste und Protokoll („Unit1.pas (12)“), ohne Ordner.</summary>
    class function Place(const AError: TAtlasInsightError): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults;

function Normalize(const AFileName: string): string;
begin
  Result := AnsiLowerCase(AFileName).Replace('/', '\');
end;

function IsError(const AMessage: TAtlasCompilerMessage): Boolean;
begin
  Result := (AMessage.Severity = TAtlasCompilerSeverity.Error) or (AMessage.Severity = TAtlasCompilerSeverity.Fatal);
end;

/// <summary>Meldet der Compiler an der Stelle von AError einen Fehler?</summary>
function CompilerReports(const AError: TAtlasInsightError; const AMessages: TArray<TAtlasCompilerMessage>): Boolean;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := False;
  for mMessage in AMessages do
  begin
    if IsError(mMessage) and (mMessage.Line = AError.Line) and
      TAtlasErrorInsightCheck.SameFile(mMessage.FileName, AError.FileName) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

procedure SortErrors(var AErrors: TArray<TAtlasInsightError>);
var
  mCompare: TComparison<TAtlasInsightError>;
begin
  mCompare :=
    function(const ALeft, ARight: TAtlasInsightError): Integer
    begin
      Result := CompareStr(Normalize(ALeft.FileName), Normalize(ARight.FileName));
      if Result = 0 then
      begin
        Result := ALeft.Line - ARight.Line;
      end;
      if Result = 0 then
      begin
        Result := ALeft.Column - ARight.Column;
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Text, ARight.Text);
      end;
    end;
  TArray.Sort<TAtlasInsightError>(AErrors, TComparer<TAtlasInsightError>.Construct(mCompare));
end;

{ TAtlasErrorInsightCheck }

class function TAtlasErrorInsightCheck.SameFile(const ALeft, ARight: string): Boolean;
begin
  Result := (ALeft <> '') and (Normalize(ALeft) = Normalize(ARight));
end;

class function TAtlasErrorInsightCheck.Place(const AError: TAtlasInsightError): string;
var
  mName: string;
  mIndex: Integer;
begin
  mName := AError.FileName;
  for mIndex := Length(mName) downto 1 do
  begin
    if (mName[mIndex] = '\') or (mName[mIndex] = '/') then
    begin
      mName := Copy(mName, mIndex + 1, MaxInt);
      Break;
    end;
  end;
  Result := mName + ' (' + IntToStr(AError.Line) + ')';
end;

class function TAtlasErrorInsightCheck.Compare(const AErrors: TArray<TAtlasInsightError>;
  const AMessages: TArray<TAtlasCompilerMessage>; ASucceeded: Boolean): TAtlasInsightVerdict;
var
  mError: TAtlasInsightError;
begin
  Result := Default(TAtlasInsightVerdict);
  if not ASucceeded then
  begin
    Exit;
  end;
  Result.Judged := True;
  for mError in AErrors do
  begin
    if CompilerReports(mError, AMessages) then
    begin
      Inc(Result.Confirmed);
    end
    else
    begin
      Result.Unconfirmed := Result.Unconfirmed + [mError];
    end;
  end;
  SortErrors(Result.Unconfirmed);
end;

end.
