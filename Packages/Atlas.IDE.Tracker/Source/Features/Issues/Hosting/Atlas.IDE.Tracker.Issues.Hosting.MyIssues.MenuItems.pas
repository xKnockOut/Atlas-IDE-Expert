/// <summary>Einträge im Kontextmenü von „Meine Issues“: Beobachten und gesperrte Einträge.</summary>
/// <remarks>
/// Den Stand liefert die Quelle der Liste (IAtlasIssuesSource); welches Issue ein Klick meint, bestimmt das Menü in
/// Atlas.IDE.Tracker.Issues.Hosting.MyIssues.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.MenuItems;

interface

uses
  System.Classes,
  Vcl.Menus,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView;

type
  /// <summary>Aktion der Quelle ASource mit dem Issue AIssue, nach dem eigenen Ereignis ausgeführt.</summary>
  TAtlasIssuesItemAction = reference to procedure(const ASource: IAtlasIssuesSource;
    const AIssue: TAtlasTrackerIssue);
  /// <summary>Führt AAction für das Issue des Menüs aus; nichts ohne.</summary>
  TAtlasIssuesItemSend = reference to procedure(const AAction: TAtlasIssuesItemAction);

  /// <summary>Eintrag „Beobachten“ bzw. „Nicht mehr beobachten“ (#2435) im Kontextmenü der Liste.</summary>
  TAtlasTrackerIssuesStarItem = class(TMenuItem)
  private
    /// <summary>Führt eine Aktion für das Issue des Menüs aus.</summary>
    FSend: TAtlasIssuesItemSend;
    /// <summary>Klick: Issue beobachten oder nicht mehr.</summary>
    procedure Toggle(Sender: TObject);
  public
    /// <summary>Eintrag am Ende von AMenu; er gehört dem Menü und schaltet über ASend um.</summary>
    constructor CreateIn(AMenu: TPopupMenu; const ASend: TAtlasIssuesItemSend);
    /// <summary>Stand von AIssue aus der Liste AView von ASource; AHasItem False = keine Zeile.</summary>
    procedure ShowFor(const ASource: IAtlasIssuesSource; const AView: TAtlasIssuesView; AHasItem: Boolean;
      const AIssue: TAtlasTrackerIssue);
    /// <summary>AItem mit ACaption, gesperrt mit dem Grund ALock ('' = frei) oder solange AAllowed fehlt.</summary>
    class procedure Lock(AItem: TMenuItem; const ACaption, ALock: string; AAllowed: Boolean); static;
  end;

implementation

uses
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Stars;

{ TAtlasTrackerIssuesStarItem }

/// <summary>Stern von AIssue aus der Liste AView; AHasItem False = keine Zeile, kein Stern.</summary>
/// <remarks>Eigene Routine, weil TMenuItem.Default in den Methoden des Eintrags Default(…) verdeckt.</remarks>
function StarOfRow(const ASource: IAtlasIssuesSource; const AView: TAtlasIssuesView; AHasItem: Boolean;
  const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
begin
  Result := Default(TAtlasTrackerStarState);
  if AHasItem then
  begin
    Result := ASource.Tools.StarOf(AView, AIssue);
  end;
end;

constructor TAtlasTrackerIssuesStarItem.CreateIn(AMenu: TPopupMenu; const ASend: TAtlasIssuesItemSend);
begin
  inherited Create(AMenu);
  FSend := ASend;
  OnClick := Toggle;
  AMenu.Items.Add(Self);
end;

procedure TAtlasTrackerIssuesStarItem.Toggle(Sender: TObject);
begin
  FSend(
    procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
    begin
      ASource.IssueAction(AIssue, TAtlasIssueAction.Star);
    end);
end;

procedure TAtlasTrackerIssuesStarItem.ShowFor(const ASource: IAtlasIssuesSource; const AView: TAtlasIssuesView;
  AHasItem: Boolean; const AIssue: TAtlasTrackerIssue);
var
  mStar: TAtlasTrackerStarState;
  mCaption: string;
begin
  mStar := StarOfRow(ASource, AView, AHasItem, AIssue);
  mCaption := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStar);
  if mStar.Starred then
  begin
    mCaption := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesUnstar);
  end;
  Visible := mStar.Available;
  Lock(Self, mCaption, mStar.Lock, mStar.CanToggle);
end;

class procedure TAtlasTrackerIssuesStarItem.Lock(AItem: TMenuItem; const ACaption, ALock: string; AAllowed: Boolean);
begin
  AItem.Caption := TAtlasControlLocks.MenuCaption(ACaption, ALock);
  AItem.Enabled := AAllowed and (ALock = '');
end;

end.
