/// <summary>Baum des Doku-Fensters (atlas/docTree) im Hintergrund, je Index-Generation, Einstellung und Dateiliste.
/// </summary>
/// <remarks>
/// Host-Rolle Core: beantwortet atlas/docTree {textDocument?} über TDocTreeJob: Ohne Baum zum Stand kommt sofort
/// {"pending": true}, mit älterem Baum dieser mit "stale": true; die Abdeckung parst jede Datei und dauert in großen
/// Projektgruppen länger als das Zeitlimit einer Anfrage. "projects" nennt je Projekt der Gruppe Datei, Name,
/// Abdeckung und Units (TDocTreeProjects); einen älteren Baum gibt es nur zu denselben Projekten und Dateien, nach
/// einem Projektwechsel kommt "pending".</remarks>
unit Core.DocBrowser.Tree;

interface

uses
  System.JSON,
  Atlas.Text.TestSeam,
  Core.DocBrowser.Source,
  Core.DocBrowser.TreeJob;

type
  /// <summary>atlas/docTree im Hintergrund: ein Baum je Index-Generation, Einstellung und Dateiliste.</summary>
  TCoreDocTree = class
  private
    FSource: TCoreDocSource;
    FJob: TDocTreeJob;
  public
    /// <summary>Doku-Browser aus ASource.</summary>
    constructor Create(const ASource: TCoreDocSource);
    /// <summary>Bricht eine laufende Rechnung ab.</summary>
    destructor Destroy; override;
    /// <summary>Antwort auf atlas/docTree mit AParams; der Aufrufer übernimmt sie.</summary>
    function Answer(const AParams: TJSONValue): TJSONValue;
    /// <summary>Wartet auf die laufende Rechnung (Tests).</summary>
    [TestSeam]
    procedure WaitIdle;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.DocBrowser.Model,
  Atlas.Common.JsonRpc.Contract,
  Core.DocBrowser.Projects;

{ TCoreDocTree }

constructor TCoreDocTree.Create(const ASource: TCoreDocSource);
begin
  inherited Create;
  FSource := ASource;
  FJob := TDocTreeJob.Create;
end;

destructor TCoreDocTree.Destroy;
begin
  FJob.Free;
  inherited Destroy;
end;

/// <summary>Rechnung des Baums für den Arbeiter; AJson sind die Parameter der Anfrage als Text, denn die Anfrage
/// ist vorbei, wenn der Arbeiter rechnet. AProjects sind die Projekte beim Stellen der Anfrage.</summary>
function TreeCompute(const ASource: TCoreDocSource; const AJson: string;
  const AProjects: TArray<TDocTreeProject>): TDocTreeCompute;
var
  mSource: TCoreDocSource;
  mJson: string;
  mProjects: TArray<TDocTreeProject>;
begin
  mSource := ASource;
  mJson := AJson;
  mProjects := AProjects;
  Result :=
    function(const ACancelled: TFunc<Boolean>): string
    var
      mParams: TJSONValue;
      mBrowser: TDocBrowser;
      mTree: TJSONObject;
    begin
      mParams := TJSONValue.ParseJSONValue(mJson);
      try
        mBrowser := mSource.Browser(mParams, ACancelled);
      finally
        mParams.Free;
      end;
      try
        mTree := mBrowser.Tree;
        try
          TDocTreeProjects.AddTo(mTree, mProjects);
          Result := mTree.ToJSON([]);
        finally
          mTree.Free;
        end;
      finally
        mBrowser.Free;
      end;
    end;
end;

function ParamsText(const AParams: TJSONValue): string;
begin
  Result := '{}';
  if AParams <> nil then
  begin
    Result := AParams.ToJSON([]);
  end;
end;

/// <summary>Umfang des Baums: Doku am Rumpf, die Dateien und die Projekte mit ihren Dateien. Ein älterer Baum
/// gilt nur zum selben Umfang.</summary>
function TreeScope(const ASource: TCoreDocSource; const AParams: TJSONValue;
  const AProjects: TArray<TDocTreeProject>): string;
begin
  Result := BoolToStr(ASource.BodyDocs(AParams), True) + '|' + string.Join(#10, ASource.ProjectFiles()) + '|' +
    TDocTreeProjects.Scope(AProjects);
end;

/// <summary>Schlüssel des Baums: Stand des Index und Umfang AScope.</summary>
function TreeKey(const ASource: TCoreDocSource; const AScope: string): string;
var
  mGeneration: Int64;
begin
  mGeneration := 0;
  if ASource.Index <> nil then
  begin
    mGeneration := ASource.Index.Generation;
  end;
  Result := IntToStr(mGeneration) + '|' + AScope;
end;

function TCoreDocTree.Answer(const AParams: TJSONValue): TJSONValue;
var
  mOutcome: TDocTreeOutcome;
  mAnswer: TJSONObject;
  mProjects: TArray<TDocTreeProject>;
  mScope: string;
begin
  mProjects := FSource.ProjectList;
  // Die IDE nennt ihr aktives Projekt: Solange der Server es nicht kennt (Projektwechsel), gibt es keinen Baum,
  // auch keinen alten.
  if not TDocTreeProjects.Contains(mProjects, TCoreDocSource.Field(AParams, 'expectedProject')) then
  begin
    mAnswer := TJSONObject.Create;
    mAnswer.AddPair('pending', TJSONBool.Create(True));
    Exit(mAnswer);
  end;
  mScope := TreeScope(FSource, AParams, mProjects);
  try
    mOutcome := FJob.Take(mScope, TreeKey(FSource, mScope),
      TreeCompute(FSource, ParamsText(AParams), mProjects));
  except
    on E: EDocTreeJob do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, E.Message));
  end;
  if mOutcome.State = TDocTreeState.Pending then
  begin
    mAnswer := TJSONObject.Create;
    mAnswer.AddPair('pending', TJSONBool.Create(True));
    Exit(mAnswer);
  end;
  mAnswer := TJSONObject.ParseJSONValue(mOutcome.Json) as TJSONObject;
  if mOutcome.State = TDocTreeState.Stale then
  begin
    mAnswer.AddPair('stale', TJSONBool.Create(True));
  end;
  Result := mAnswer;
end;

procedure TCoreDocTree.WaitIdle;
begin
  FJob.WaitIdle;
end;

end.
