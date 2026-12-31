/// <summary>Regeln der Compilerläufe für die Kosten einer Änderung: welche Läufe zählen, wie lange sie dauerten und wie
/// viele Units sie neu übersetzten.</summary>
/// <remarks>
/// Kosten der tatsächlichen Änderung (#2636), Auswertung der Läufe ohne Open Tools API und VCL. Neu übersetzte Units
/// zählt sie an den .dcu-Dateien im Ausgabeordner, die seit dem Start des Laufs geschrieben wurden; der Start ergibt
/// sich aus der Dauer mit etwas Spielraum. Die Liste der .dcu-Dateien reicht die Shell herein.</remarks>
unit Atlas.IDE.Build.ChangeCost.Providers.Runs;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.ChangeCost.Contract;

type
  TAtlasChangeCostRuns = class(TInterfacedObject, IAtlasChangeCostRuns)
  private
    FDcus: TAtlasChangeCostDcus;
    /// <summary>Zahl der .dcu-Dateien von AProject, die ein Lauf von ADurationMs geschrieben hat, der gerade zu Ende
    /// ist.</summary>
    function Recompiled(const AProject: TAtlasCompileProject; ADurationMs: Int64): Integer;
  public
    /// <summary>Merkt, woher die .dcu-Dateien eines Projekts kommen.</summary>
    constructor Create(const ADcus: TAtlasChangeCostDcus);
    /// <inheritdoc/>
    function IsSource(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function CountsAsBuild(const AProject: TAtlasCompileProject): Boolean;
    /// <inheritdoc/>
    function Measure(const AProject: TAtlasCompileProject): TAtlasChangeMeasure;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils;

const
  /// <summary>Spielraum für den Start des Laufs, wenn .dcu-Dateien dem Lauf zugerechnet werden.</summary>
  cSlackMs = 3000;
  cSourceExtensions: array[0..2] of string = ('.pas', '.dpr', '.dpk');

/// <summary>Dauer des Laufs: die des Projekts, sonst die der ganzen Gruppe.</summary>
function RunLength(const AProject: TAtlasCompileProject): Int64;
begin
  Result := AProject.DurationMs;
  if Result <= 0 then
  begin
    Result := AProject.GroupDurationMs;
  end;
end;

{ TAtlasChangeCostRuns }

constructor TAtlasChangeCostRuns.Create(const ADcus: TAtlasChangeCostDcus);
begin
  inherited Create;
  FDcus := ADcus;
end;

function TAtlasChangeCostRuns.IsSource(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), cSourceExtensions);
end;

function TAtlasChangeCostRuns.CountsAsBuild(const AProject: TAtlasCompileProject): Boolean;
begin
  // Hintergrundprüfungen (#548) sind kein Build; Bereinigen und Linken übersetzen nichts.
  Result := not AProject.Background and (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]);
end;

function TAtlasChangeCostRuns.Recompiled(const AProject: TAtlasCompileProject; ADurationMs: Int64): Integer;
var
  mFile: string;
  mSince: TDateTime;
begin
  Result := 0;
  mSince := IncMilliSecond(Now, -(ADurationMs + cSlackMs));
  for mFile in FDcus(AProject) do
  begin
    if TFile.GetLastWriteTime(mFile) >= mSince then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasChangeCostRuns.Measure(const AProject: TAtlasCompileProject): TAtlasChangeMeasure;
begin
  Result := Default(TAtlasChangeMeasure);
  Result.DurationMs := RunLength(AProject);
  Result.Units := Recompiled(AProject, Result.DurationMs);
end;

end.
