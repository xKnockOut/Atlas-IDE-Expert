/// <summary>Laufzeitdateien eines Programms mit Fundort, Version, Hersteller und SHA-256 als Bericht (#573).</summary>
/// <remarks>
/// Laufzeitdateien eines Programms mit Fundort auf diesem Rechner (#573): Zu jeder bekannten Datei (Finder,
/// Begleitdateien bekannter Units) der Fundort in der Suchreihenfolge von Windows, Version, Hersteller und SHA-256,
/// dazu die Angabe, ob die Datei neben die exe kopiert werden darf. Systemdateien von Windows erscheinen
/// nicht.</remarks>
unit Atlas.Common.RuntimeFiles.Report;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract;

type
  TRuntimeReport = class
  public
    /// <summary>Fundorte zu AKnown: eine Datei ohne Fundort wird gesucht (ASearch), eine mit Fundort nur
    /// eingeordnet. Je Dateiname einmal (die erste Angabe zählt), nach Art und Namen sortiert.</summary>
    class function Build(const AFiles: IRuntimeFileSystem; const AKnown: TArray<TRuntimeFile>;
      const ASearch: TRuntimeSearch): TArray<TRuntimeReportItem>; static;
    /// <summary>Darf die Datei neben die exe kopiert werden? Gefunden, nicht schon dort, keine Systemdatei.</summary>
    class function CanCopy(ALocation: TRuntimeLocation): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.RuntimeFiles.Finder,
  Atlas.Common.RuntimeFiles.Locator,
  Atlas.Common.RuntimeFiles.Internals.SystemFiles;

function ItemOf(const AFiles: IRuntimeFileSystem; const AKnown: TRuntimeFile; const ASearch: TRuntimeSearch):
  TRuntimeReportItem;
var
  mPath: string;
begin
  Result := Default(TRuntimeReportItem);
  Result.Info := AKnown;
  if AKnown.FileName <> '' then
  begin
    Result.Location := TRuntimeLocator.Classify(AKnown.FileName, ASearch);
  end
  else
  begin
    Result.Location := TRuntimeLocator.Locate(AFiles, AKnown.Name, AKnown.Kind, ASearch, mPath);
    if mPath <> '' then
    begin
      Result.Info.Name := Copy(mPath, LastDelimiter('\/', mPath) + 1, MaxInt);
      TRuntimeFileFinder.Describe(AFiles, mPath, Result.Info);
    end;
  end;
  Result.CanCopy := TRuntimeReport.CanCopy(Result.Location);
end;

{ TRuntimeReport }

class function TRuntimeReport.CanCopy(ALocation: TRuntimeLocation): Boolean;
begin
  Result := ALocation in [TRuntimeLocation.SearchPath, TRuntimeLocation.Installation];
end;

class function TRuntimeReport.Build(const AFiles: IRuntimeFileSystem; const AKnown: TArray<TRuntimeFile>;
  const ASearch: TRuntimeSearch): TArray<TRuntimeReportItem>;
var
  mList: TList<TRuntimeReportItem>;
  mSeen: TDictionary<string, Boolean>;
  mKnown: TRuntimeFile;
begin
  mList := TList<TRuntimeReportItem>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mKnown in AKnown do
    begin
      if mSeen.ContainsKey(LowerCase(mKnown.Name)) or TSystemFiles.IsSystemFile(mKnown.Name) then
      begin
        Continue;
      end;
      mSeen.Add(LowerCase(mKnown.Name), True);
      mList.Add(ItemOf(AFiles, mKnown, ASearch));
    end;
    mList.Sort(TComparer<TRuntimeReportItem>.Construct(
      function(const ALeft, ARight: TRuntimeReportItem): Integer
      begin
        Result := Ord(ALeft.Info.Kind) - Ord(ARight.Info.Kind);
        if Result = 0 then
        begin
          Result := CompareText(ALeft.Info.Name, ARight.Info.Name);
        end;
        if Result = 0 then
        begin
          Result := CompareStr(ALeft.Info.Name, ARight.Info.Name);
        end;
      end));
    Result := mList.ToArray;
  finally
    mSeen.Free;
    mList.Free;
  end;
end;

end.
