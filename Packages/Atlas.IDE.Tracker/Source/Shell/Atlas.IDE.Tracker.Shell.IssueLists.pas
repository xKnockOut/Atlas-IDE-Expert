/// <summary>Verteilt Klicks auf Issue-Listen des Ergebnisfensters an Zeilenhistorie und Issue-Nennungen.</summary>
/// <remarks>
/// Das Ergebnisfenster kennt einen Empfänger für Klick und Doppelklick der
/// Issue-Listen. Zwei Teile des Moduls zeigen dort Listen: „Issues zu dieser Methode“
/// (#1275, positive Nummern) und „Offene Issues zu dieser Unit“ (#2139, negative). Rolle
/// Shell. Ohne Teil hält das Fenster keinen Rückruf des Moduls (Regel 3). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueLists;

interface

uses
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkHooks;

type
{$SCOPEDENUMS ON}
  /// <summary>Teile, die Issue-Listen zeigen.</summary>
  TAtlasIssueListOwner = (Blame, Mentions);
{$SCOPEDENUMS OFF}

  /// <summary>Meldet die Teile am Ergebnisfenster an.</summary>
  TAtlasTrackerIssueLists = class
  public
    /// <summary>Klick und Doppelklick der Listen von AOwner; beide nil löst ihn.</summary>
    class procedure Use(AOwner: TAtlasIssueListOwner; const AOpen, ACommit: TAtlasCodeLinksListAction); static;
    /// <summary>Wem die Liste mit der Nummer AList gehört.</summary>
    class function OwnerOf(AList: Integer): TAtlasIssueListOwner; static;
  end;

implementation

uses
  Atlas.IDE.Base.Platform.Results.Window;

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
  if AList < 0 then
  begin
    Result := TAtlasIssueListOwner.Mentions;
  end;
end;

class procedure TAtlasTrackerIssueLists.Use(AOwner: TAtlasIssueListOwner;
  const AOpen, ACommit: TAtlasCodeLinksListAction);
begin
  GOpen[AOwner] := AOpen;
  GCommit[AOwner] := ACommit;
  if Assigned(GOpen[TAtlasIssueListOwner.Blame]) or Assigned(GOpen[TAtlasIssueListOwner.Mentions]) then
  begin
    TAtlasIdeResultsWindow.OnIssueOpen := Open;
    TAtlasIdeResultsWindow.OnIssueCommit := Commit;
  end
  else
  begin
    TAtlasIdeResultsWindow.OnIssueOpen := nil;
    TAtlasIdeResultsWindow.OnIssueCommit := nil;
  end;
end;

end.
