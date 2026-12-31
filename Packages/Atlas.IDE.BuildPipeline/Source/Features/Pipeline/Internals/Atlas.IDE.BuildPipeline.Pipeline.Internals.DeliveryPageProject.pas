/// <summary>Symbol und Ressourcenskripte eines Projekts aus der .dproj (#2661), ohne Open Tools API.</summary>
/// <remarks>
/// Die Seite „Auslieferung“ liest sie wie die Bereitstellung (#2659) von der Platte. Die IDE hält beides in Optionen,
/// deren Namen sich je Version ändern; die Datei bleibt dafür der sichere Weg.
/// - Symbol: das erste nicht leere Element Icon_MainIcon ohne $(BDS) (das mitgelieferte Symbol der IDE ist vollständig
///   und wird nicht geprüft).
/// - Ressourcen: die Dateien der Elemente RcCompile (Attribut Include).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Internals.DeliveryPageProject;

interface

type
  /// <summary>Liest Symbol und Ressourcenskripte aus dem Text einer .dproj.</summary>
  TAtlasDeliveryPageProject = class
  public
    /// <summary>Wert von Icon_MainIcon (wie in der .dproj, Pfad relativ zum Projekt); '' ohne eigenes Symbol.
    /// </summary>
    class function IconFile(const ADprojText: string): string; static;
    /// <summary>Include-Werte der Elemente RcCompile (wie in der .dproj), ohne Doppelte.</summary>
    class function ResourceScripts(const ADprojText: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  cIconOpen = '<Icon_MainIcon>';
  cIconClose = '</Icon_MainIcon>';
  cRcOpen = '<RcCompile ';
  cInclude = 'Include="';
  cIdeFolder = '$(BDS)';

class function TAtlasDeliveryPageProject.IconFile(const ADprojText: string): string;
var
  mFrom, mStart, mEnd: Integer;
  mValue: string;
begin
  Result := '';
  mFrom := 1;
  repeat
    mStart := PosEx(cIconOpen, ADprojText, mFrom);
    if mStart = 0 then
    begin
      Exit;
    end;
    Inc(mStart, Length(cIconOpen));
    mEnd := PosEx(cIconClose, ADprojText, mStart);
    if mEnd = 0 then
    begin
      Exit;
    end;
    mValue := Trim(Copy(ADprojText, mStart, mEnd - mStart));
    if (mValue <> '') and not ContainsText(mValue, cIdeFolder) then
    begin
      Exit(mValue);
    end;
    mFrom := mEnd;
  until False;
end;

class function TAtlasDeliveryPageProject.ResourceScripts(const ADprojText: string): TArray<string>;
var
  mFrom, mStart, mEnd: Integer;
  mValue: string;
begin
  Result := nil;
  mFrom := 1;
  while True do
  begin
    mStart := PosEx(cRcOpen, ADprojText, mFrom);
    if mStart = 0 then
    begin
      Exit;
    end;
    mFrom := mStart + Length(cRcOpen);
    mStart := PosEx(cInclude, ADprojText, mFrom);
    mEnd := PosEx('>', ADprojText, mFrom);
    if (mStart = 0) or ((mEnd > 0) and (mStart > mEnd)) then
    begin
      Continue;
    end;
    Inc(mStart, Length(cInclude));
    mEnd := PosEx('"', ADprojText, mStart);
    if mEnd = 0 then
    begin
      Exit;
    end;
    mValue := Copy(ADprojText, mStart, mEnd - mStart);
    if not MatchText(mValue, Result) then
    begin
      Result := Result + [mValue];
    end;
  end;
end;

end.
