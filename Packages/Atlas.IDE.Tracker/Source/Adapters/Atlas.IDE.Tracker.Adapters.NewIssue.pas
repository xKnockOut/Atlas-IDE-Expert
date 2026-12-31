/// <summary>Adapter: erfüllt IAtlasIssueCreation („Issue anlegen“) aus Base über IAtlasNewIssueEntry des
/// Trackers.</summary>
/// <remarks>
/// „Issue anlegen“ für Base (#1268, #1355), Rolle Adapters: TAtlasIdeIssueCreation
/// erfüllt IAtlasIssueCreation aus Atlas.IDE.Base.Foundation.Modules, wandelt die
/// Records des Vertrags und ruft IAtlasNewIssueEntry (Atlas.IDE.Tracker.Issues.Contract.NewIssue,
/// in der IDE TAtlasNewIssueEntry aus Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue). Anlegen nur in der Komposition
/// des
/// Moduls.</remarks>
unit Atlas.IDE.Tracker.Adapters.NewIssue;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>„Issue anlegen“ für Base (#1268, #1355): wandelt die Records des Vertrags und ruft
  /// AEntry; ohne Start bzw. mit issues.create aus wirkungslos. Hauptthread.</summary>
  TAtlasIdeIssueCreation = class(TInterfacedObject, IAtlasIssueCreation)
  private
    FEntry: IAtlasNewIssueEntry;
  public
    /// <summary>Adapter, der an AEntry weiterreicht.</summary>
    constructor Create(const AEntry: IAtlasNewIssueEntry);
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure FromFindings(const AFindings: TArray<TAtlasIssueFinding>);
    /// <inheritdoc/>
    procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasIssueTextFile>);
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Attach;

{ TAtlasIdeIssueCreation }

constructor TAtlasIdeIssueCreation.Create(const AEntry: IAtlasNewIssueEntry);
begin
  inherited Create;
  FEntry := AEntry;
end;

function TAtlasIdeIssueCreation.Enabled: Boolean;
begin
  Result := (FEntry <> nil) and FEntry.Enabled;
end;

procedure TAtlasIdeIssueCreation.FromFindings(const AFindings: TArray<TAtlasIssueFinding>);
var
  mItems: TArray<TAtlasNewIssueFinding>;
  mIndex: Integer;
begin
  if not Enabled then
  begin
    Exit;
  end;
  SetLength(mItems, Length(AFindings));
  for mIndex := 0 to High(AFindings) do
  begin
    mItems[mIndex] := TAtlasNewIssueFinding.Create(AFindings[mIndex].Rule, AFindings[mIndex].Message,
      AFindings[mIndex].Location, AFindings[mIndex].LineText);
  end;
  FEntry.FromFindings(mItems);
end;

procedure TAtlasIdeIssueCreation.FromCrash(const ATitle, ADescription: string;
  const AFiles: TArray<TAtlasIssueTextFile>);
var
  mFiles: TArray<TAtlasAttachFile>;
  mIndex: Integer;
begin
  if not Enabled then
  begin
    Exit;
  end;
  SetLength(mFiles, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mFiles[mIndex] := TAtlasAttachFile.CreateText(TAtlasAttachKind.LogFile, AFiles[mIndex].Name, AFiles[mIndex].Text);
  end;
  FEntry.FromCrash(ATitle, ADescription, mFiles);
end;

end.
