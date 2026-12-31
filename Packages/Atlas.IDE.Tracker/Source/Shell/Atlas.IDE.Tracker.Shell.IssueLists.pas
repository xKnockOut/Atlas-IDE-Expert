/// <summary>Verteilt Klicks auf Issue-Listen des Ergebnisfensters an die Teile des Moduls, die sie zeigen.</summary>
/// <remarks>
/// Drei Teile des Moduls zeigen Issue-Listen im Ergebnisfenster: „Issues zu dieser Methode“ (#1275, positive
/// Nummern), „Offene Issues zu dieser Unit“ (#2139, negative) und der Hinweis an der unit-Zeile (#2440, ab
/// cAtlasUnitCountLists abwärts). Jede Liste bekommt beim Zeigen die Klicks aus Actions. Rolle Shell. Ohne Teil hält
/// das Fenster keinen Rückruf des Moduls (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueLists;

interface

uses
  Atlas.Vcl.Results.Issues,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkHooks;

const
  /// <summary>Erste Nummer der Listen des Hinweises an der unit-Zeile (#2440); sie fallen. Die Listen der
  /// Nennungen (#2139) zählen von -1 abwärts und reichen nie so weit.</summary>
  cAtlasUnitCountLists = -1000000;

type
{$SCOPEDENUMS ON}
  /// <summary>Teile, die Issue-Listen zeigen.</summary>
  TAtlasIssueListOwner = (Blame, Mentions, UnitCounts);
{$SCOPEDENUMS OFF}

  /// <summary>Klicks der Issue-Listen je Teil.</summary>
  TAtlasTrackerIssueLists = class
  public
    /// <summary>Klick und Doppelklick der Listen von AOwner; beide nil löst ihn.</summary>
    class procedure Use(AOwner: TAtlasIssueListOwner; const AOpen, ACommit: TAtlasCodeLinksListAction); static;
    /// <summary>Klick und Doppelklick für das Ergebnisfenster; gehen an den Teil, dem die Liste gehört.</summary>
    class function Actions: TAtlasIssueActions; static;
    /// <summary>Wem die Liste mit der Nummer AList gehört.</summary>
    class function OwnerOf(AList: Integer): TAtlasIssueListOwner; static;
  end;

implementation

uses
  Atlas.ToolsApi.Results.Window;

var
  /// <summary>Klick je Teil; nil ohne.</summary>
  GOpen: array[TAtlasIssueListOwner] of TAtlasCodeLinksListAction;
  /// <summary>Doppelklick je Teil; nil ohne.</summary>
  GCommit: array[TAtlasIssueListOwner] of TAtlasCodeLinksListAction;

/// <summary>Klick auf das Issue AId der Liste AList.</summary>
procedure Open(AList, AId: Integer);
begin
  if Assigned(GOpen[TAtlasTrackerIssueLists.OwnerOf(AList)]) then
  begin
    GOpen[TAtlasTrackerIssueLists.OwnerOf(AList)](AList, AId);
  end;
end;

/// <summary>Doppelklick auf die Zeile AId unter einem Issue der Liste AList.</summary>
procedure Commit(AList, AId: Integer);
begin
  if Assigned(GCommit[TAtlasTrackerIssueLists.OwnerOf(AList)]) then
  begin
    GCommit[TAtlasTrackerIssueLists.OwnerOf(AList)](AList, AId);
  end;
end;

{ TAtlasTrackerIssueLists }

class function TAtlasTrackerIssueLists.OwnerOf(AList: Integer): TAtlasIssueListOwner;
begin
  Result := TAtlasIssueListOwner.Blame;
  if AList <= cAtlasUnitCountLists then
  begin
    Result := TAtlasIssueListOwner.UnitCounts;
  end
  else if AList < 0 then
  begin
    Result := TAtlasIssueListOwner.Mentions;
  end;
end;

class function TAtlasTrackerIssueLists.Actions: TAtlasIssueActions;
begin
  Result.Open := Open;
  Result.Commit := Commit;
end;

class procedure TAtlasTrackerIssueLists.Use(AOwner: TAtlasIssueListOwner;
  const AOpen, ACommit: TAtlasCodeLinksListAction);
var
  mOwner: TAtlasIssueListOwner;
  mUsed: Boolean;
begin
  GOpen[AOwner] := AOpen;
  GCommit[AOwner] := ACommit;
  mUsed := False;
  for mOwner := Low(TAtlasIssueListOwner) to High(TAtlasIssueListOwner) do
  begin
    mUsed := mUsed or Assigned(GOpen[mOwner]);
  end;
  if not mUsed then
  begin
    TAtlasIdeResultsWindow.ReleaseIssues;
  end;
end;

end.
