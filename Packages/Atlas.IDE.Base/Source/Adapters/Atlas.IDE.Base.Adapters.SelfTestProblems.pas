/// <summary>Prüfpunkt problems.forFile für den Selbsttest: die bekannten Befunde einer Datei als Liste.</summary>
/// <remarks>
/// Prüfpunkt problems.forFile für den Selbsttest (#3638): die Befunde, die Atlas für eine Datei kennt, als Liste von
/// „Zeile:Spalte Schweregrad Regel: Meldung“ (Zeile und Spalte ab 1, Schweregrad error, warning, information oder
/// hint).
/// Das Argument nennt die Datei; ohne Argument gilt die Datei des oberen Editors. Der Wert ist erst bereit, wenn der
/// Problemspeicher die Datei schon kennt (Stamp &lt;&gt; 0), sonst wartet der Selbsttest, statt „keine Befunde“ zu
/// lesen. Base besitzt den Problemspeicher und meldet die Quelle selbst an (ProvideBaseContracts). Ohne VCL; nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Base.Adapters.SelfTestProblems;

interface

uses
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.Plugin.Problems.Contract;

const
  /// <summary>Befunde einer Datei (Liste).</summary>
  cProbeProblemsForFile = 'problems.forFile';

type
  /// <summary>Datei des oberen Editors; '' ohne Editor.</summary>
  TAtlasSelfTestActiveFile = reference to function: string;

  TAtlasSelfTestProblems = class(TInterfacedObject, IAtlasSelfTestSource)
  private
    FStore: IAtlasProblemStore;
    FActiveFile: TAtlasSelfTestActiveFile;
    /// <summary>Wert von problems.forFile; hängt nur von AStore und AActive ab, damit die Lesefunktion die Quelle
    /// nicht festhält.</summary>
    class function ReadFile(const AStore: IAtlasProblemStore; const AActive: TAtlasSelfTestActiveFile;
      const AArgument: string): TAtlasSelfTestValue; static;
  public
    /// <summary>AStore: Befunde der offenen Dateien; AActiveFile: Datei für das leere Argument (nil: keine).</summary>
    constructor Create(const AStore: IAtlasProblemStore; const AActiveFile: TAtlasSelfTestActiveFile);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Probes: TArray<TAtlasSelfTestProbe>;
    /// <summary>Zeile eines Befunds im Format des Prüfpunkts.</summary>
    class function Describe(const AProblem: TAtlasProblem): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  cSeverities: array[TAtlasProblemSeverity] of string = ('error', 'warning', 'information', 'hint');
  cProbeCaption = 'Findings of a file (argument: path; empty: the top editor file)';

{ TAtlasSelfTestProblems }

constructor TAtlasSelfTestProblems.Create(const AStore: IAtlasProblemStore;
  const AActiveFile: TAtlasSelfTestActiveFile);
begin
  inherited Create;
  FStore := AStore;
  FActiveFile := AActiveFile;
end;

destructor TAtlasSelfTestProblems.Destroy;
begin
  FActiveFile := nil;
  FStore := nil;
  inherited Destroy;
end;

class function TAtlasSelfTestProblems.Describe(const AProblem: TAtlasProblem): string;
begin
  Result := Format('%d:%d %s %s: %s', [AProblem.StartLine + 1, AProblem.StartCharacter + 1,
    cSeverities[AProblem.Severity], AProblem.Code, AProblem.Message]);
end;

class function TAtlasSelfTestProblems.ReadFile(const AStore: IAtlasProblemStore;
  const AActive: TAtlasSelfTestActiveFile; const AArgument: string): TAtlasSelfTestValue;
var
  mFile: string;
  mProblems: TArray<TAtlasProblem>;
  mIndex: Integer;
begin
  Result := Default(TAtlasSelfTestValue);
  mFile := AArgument;
  if (mFile = '') and Assigned(AActive) then
  begin
    mFile := AActive();
  end;
  if (mFile = '') or (AStore = nil) or not AStore.Available or (AStore.Stamp(mFile) = 0) then
  begin
    Exit;
  end;
  mProblems := AStore.ForFile(mFile);
  Result.Ready := True;
  Result.IsList := True;
  SetLength(Result.Items, Length(mProblems));
  for mIndex := 0 to High(mProblems) do
  begin
    Result.Items[mIndex] := Describe(mProblems[mIndex]);
  end;
end;

function TAtlasSelfTestProblems.Probes: TArray<TAtlasSelfTestProbe>;
var
  mStore: IAtlasProblemStore;
  mActive: TAtlasSelfTestActiveFile;
begin
  mStore := FStore;
  mActive := FActiveFile;
  Result := nil;
  SetLength(Result, 1);
  Result[0].Id := cProbeProblemsForFile;
  Result[0].Caption := cProbeCaption;
  Result[0].Read :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := ReadFile(mStore, mActive, AArgument);
    end;
end;

end.
