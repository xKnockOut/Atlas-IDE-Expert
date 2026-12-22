/// <summary>Adapter zwischen Mcp und dem Host: run_corpus startet Korpusläufe im Hintergrund und liest ihren Stand.
/// </summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: run_corpus (#3857) fragt über IMcpCorpus, der Host führt den Lauf in einem
/// eigenen Prozess aus (TLinterCorpusJob). Ein Adapter hält seinen Auftrag bis zum Freigeben; dabei bricht ein
/// laufender Korpuslauf ab. Erzeugt nur in Shell.* und in Tests; kennt nur den Mcp-Contract und den Host.</remarks>
unit Adapters.Mcp.Corpus;

interface

uses
  Mcp.Contract.Corpus,
  Core.Linter.CorpusJob;

type
  /// <summary>run_corpus über einen eigenen Hintergrundlauf.</summary>
  TMcpCorpusAdapter = class(TInterfacedObject, IMcpCorpus)
  private
    FJob: TLinterCorpusJob;
  public
    /// <summary>Adapter mit eigenem Auftrag über AHost.</summary>
    constructor Create(const AHost: TCorpusJobHost);
    /// <summary>Bricht einen laufenden Korpuslauf ab.</summary>
    destructor Destroy; override;
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TCorpusJobHost): IMcpCorpus; static;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpCorpusQuery; out AFailed: Boolean): string;
  end;

implementation

constructor TMcpCorpusAdapter.Create(const AHost: TCorpusJobHost);
begin
  inherited Create;
  FJob := TLinterCorpusJob.Create(AHost);
end;

destructor TMcpCorpusAdapter.Destroy;
begin
  FJob.Free;
  inherited Destroy;
end;

class function TMcpCorpusAdapter.New(const AHost: TCorpusJobHost): IMcpCorpus;
begin
  Result := TMcpCorpusAdapter.Create(AHost);
end;

function TMcpCorpusAdapter.Run(const AQuery: TMcpCorpusQuery; out AFailed: Boolean): string;
var
  mRequest: TCorpusJobRequest;
begin
  mRequest := Default(TCorpusJobRequest);
  mRequest.ListFile := AQuery.ListFile;
  mRequest.CompareFile := AQuery.CompareFile;
  mRequest.StatusOnly := AQuery.StatusOnly;
  mRequest.Cancel := AQuery.Cancel;
  mRequest.CheckFolder := AQuery.CheckFolder;
  Result := FJob.Run(mRequest, AFailed);
end;

end.
