/// <summary>Einträge im Kontextmenü von „Meine Issues“: Beobachten und gesperrte Einträge.</summary>
/// <remarks>
/// Den Stand liefert die Quelle der Liste (IAtlasIssuesSource); was ein Klick auslöst, bestimmt das Menü in
/// Atlas.IDE.Tracker.Issues.Hosting.MyIssues.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.MenuItems;

interface

uses
  System.Classes,
  Vcl.Menus,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView;

type
  /// <summary>Eintrag „Beobachten“ bzw. „Nicht mehr beobachten“ (#2435) im Kontextmenü der Liste.</summary>
  TAtlasTrackerIssuesStarItem = class(TMenuItem)
  public
    /// <summary>Eintrag am Ende von AMenu; er gehört dem Menü und meldet AClick.</summary>
    constructor CreateIn(AMenu: TPopupMenu; const AClick: TNotifyEvent);
    /// <summary>Stand von AIssue aus ASource; AHasItem False = keine Zeile.</summary>
    procedure ShowFor(const ASource: IAtlasIssuesSource; AHasItem: Boolean; const AIssue: TAtlasTrackerIssue);
    /// <summary>AItem mit ACaption, gesperrt mit dem Grund ALock ('' = frei) oder solange AAllowed fehlt.</summary>
    class procedure Lock(AItem: TMenuItem; const ACaption, ALock: string; AAllowed: Boolean); static;
  end;

implementation

uses
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Stars;

{ TAtlasTrackerIssuesStarItem }

/// <summary>Stern von AIssue; AHasItem False = keine Zeile, kein Stern.</summary>
/// <remarks>Eigene Routine, weil TMenuItem.Default in den Methoden des Eintrags Default(…) verdeckt.</remarks>
function StarOfRow(const ASource: IAtlasIssuesSource; AHasItem: Boolean;
  const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
begin
  Result := Default(TAtlasTrackerStarState);
  if AHasItem then
  begin
    Result := ASource.StarOf(AIssue);
  end;
end;

constructor TAtlasTrackerIssuesStarItem.CreateIn(AMenu: TPopupMenu; const AClick: TNotifyEvent);
begin
  inherited Create(AMenu);
  OnClick := AClick;
  AMenu.Items.Add(Self);
end;

procedure TAtlasTrackerIssuesStarItem.ShowFor(const ASource: IAtlasIssuesSource; AHasItem: Boolean;
  const AIssue: TAtlasTrackerIssue);
var
  mStar: TAtlasTrackerStarState;
  mCaption: string;
begin
  mStar := StarOfRow(ASource, AHasItem, AIssue);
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
