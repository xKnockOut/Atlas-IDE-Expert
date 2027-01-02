/// <summary>Typen des Fensters „Atlas-Issue“ (#1264) für den Frame und seine Teile.</summary>
/// <remarks>
/// Knöpfe und Teile des Inhalts (Tag der Steuerelemente), feste Steuerelemente (TAtlasIssueFrameParts) und Inhalt des
/// gezeigten Issues (TAtlasIssueFrameContent). Schalter, Zustand zwischen den Aufrufen und Wünsche an die Steuerung
/// stehen in Atlas.IDE.Tracker.Issues.Contract.IssueView. Der Frame selbst steht in
/// Atlas.IDE.Tracker.Issues.Hosting.IssueFrame, seine Teile in den Units
/// Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.*.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types;

interface

uses
  System.SysUtils,
  System.Actions,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.ActnList,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.DocBox,
  Atlas.IDE.Tracker.Issues.Hosting.DevelopmentView,
  Atlas.IDE.Tracker.Issues.Hosting.FieldsPlace,
  Atlas.IDE.Tracker.Issues.Hosting.HistoryView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor;

type
  {$SCOPEDENUMS ON}
  /// <summary>Feste Knöpfe, Reiter und Aktionen (Tag = cAtlasIssueToolTag + Ord).</summary>
  TAtlasIssueTool = (Back, Forward, Start, Finish, Review, Browse, CopyKey, Attach, Refresh, Fix, CommentSend, Pages,
    Summarize, Star);
  /// <summary>Teile des Inhalts (Tag = cAtlasIssuePartTag + Ord).</summary>
  TAtlasIssuePart = (Title, Older, AddTask, Image, Attachment, Link, LinkTree, CreateSubtask, AddLink,
    /// <summary>Zusammenfassung (#2462): Unit öffnen (Hint = Pfad), neu zusammenfassen, als Kommentar übernehmen.
    /// </summary>
    SummaryUnit, SummaryAgain, SummaryComment,
    /// <summary>Tests der Checkliste (#2644): belegte Punkte abhaken, verwaiste Verknüpfung lösen (Hint = Punkt).
    /// </summary>
    CheckCovered, UnlinkOrphan,
    /// <summary>„Punkt hinzufügen …“ unter einem Textfeld (#3640); das Feld nennt FieldTasks.</summary>
    AddFieldTask,
    /// <summary>Tag-Zeile (#3803); was geschehen soll, steht in ihrem Request.</summary>
    Tags);
  {$SCOPEDENUMS OFF}

const
  /// <summary>Tag der festen Knöpfe ab hier, der Teile des Inhalts ab cAtlasIssuePartTag.</summary>
  cAtlasIssueToolTag = 1;
  cAtlasIssuePartTag = 100;

type

  /// <summary>Feste Steuerelemente des Frames; sie gehören dem Frame.</summary>
  TAtlasIssueFrameParts = record
    /// <summary>Werkzeugleiste; bricht bei schmalem Fenster in eine zweite Zeile um.</summary>
    Tools: TFlowPanel;
    Back: TButton;
    Forward: TButton;
    Start: TButton;
    /// <summary>„Beenden …“ (#1266).</summary>
    Finish: TButton;
    /// <summary>„Prüfen …“ (#2126) für ein Issue im Prüfzustand.</summary>
    Review: TButton;
    Browse: TButton;
    /// <summary>„★ Beobachten“ bzw. „★ Beobachtet“ (#2435); nur bei einem Tracker mit Sternen.</summary>
    Star: TButton;
    CopyKey: TButton;
    Attach: TButton;
    /// <summary>„Zusammenfassen“ (#2462) und sein Eintrag im Kontextmenü.</summary>
    Summarize: TButton;
    Menu: TPopupMenu;
    AttachItem: TMenuItem;
    SummarizeItem: TMenuItem;
    Refresh: TButton;
    CommentPanel: TPanel;
    CommentHint: TLabel;
    /// <summary>Kommentar-Editor (#1278); CommentEdit ist sein Memo.</summary>
    Comment: TAtlasCommentEditor;
    CommentEdit: TMemo;
    CommentSend: TButton;
    CommentNote: TLabel;
    Progress: TProgressBar;
    Status: TPanel;
    StatusLabel: TLabel;
    Fix: TButton;
    Pages: TPageControl;
    DetailsSheet: TTabSheet;
    DevelopmentSheet: TTabSheet;
    /// <summary>Inhalt des Reiters „Entwicklung“ (#1269).</summary>
    Development: TAtlasIssueDevelopmentView;
    HistorySheet: TTabSheet;
    /// <summary>Inhalt des Reiters „Verlauf“ (#2451).</summary>
    History: TAtlasIssueHistoryList;
    Scroll: TScrollBox;
    /// <summary>Feldleiste (#2434) neben dem Bildlauf bzw. darin unter dem Kopf; gehört dem Reiterblatt.</summary>
    Fields: TAtlasIssueFieldsPlace;
    Empty: TLabel;
    Actions: TActionList;
    BackAction: TAction;
    ForwardAction: TAction;
  end;

  /// <summary>„Punkt hinzufügen …“ unter dem Textfeld Field (#3640).</summary>
  TAtlasIssueFieldTaskLink = record
    Field: string;
    Link: TLabel;
  end;

  /// <summary>Inhalt des gezeigten Issues; entsteht bei jedem Neuaufbau, nil ohne den Teil.</summary>
  TAtlasIssueFrameContent = record
    Images: TList<TAtlasIssueImageBox>;
    Docs: TList<TAtlasIssueDocBox>;
    /// <summary>Kopf mit Kennung, Titel und Abzeichen.</summary>
    Head: TAtlasIssueCard;
    KeyLabel: TLabel;
    TitleLabel: TLabel;
    Badges: TAtlasIssueBadgeBar;
    /// <summary>Tag-Zeile (#3803); nil ohne issues.tags bzw. ohne Tags, wenn sie nur zu lesen sind.</summary>
    Tags: TAtlasIssueTagBar;
    Attachments: TListView;
    Links: TListView;
    /// <summary>Verknüpfungen als Baum (#1279): Node.Data = Index + 1 in TreeLinks, Gruppen nil.</summary>
    LinkTree: TTreeView;
    TreeLinks: TArray<TAtlasTrackerLink>;
    CreateSubtask: TButton;
    AddLink: TButton;
    /// <summary>„n ältere Kommentare“.</summary>
    Older: TLabel;
    /// <summary>Doku-Fläche mit dem ersten Kästchen; nil ohne.</summary>
    TaskBox: TAtlasIssueDocBox;
    /// <summary>„Punkt hinzufügen …“; nil ohne Checkliste oder ohne Checklists, verborgen mit ChecklistReadOnly.
    /// </summary>
    AddTask: TLabel;
    /// <summary>„2 Punkte sind jetzt durch Tests belegt · Abhaken“ (#2644); nil ohne belegte offene Punkte, verborgen
    /// mit ChecklistReadOnly.</summary>
    Covered: TLabel;
    /// <summary>„Als Kommentar übernehmen“ unter der Zusammenfassung (#2462); nil ohne.</summary>
    SummaryComment: TLabel;
    /// <summary>Kopf des hervorgehobenen Kommentars (#1271).</summary>
    AnchorHead: TControl;
    /// <summary>Hervorgehobener Kommentar (Index in Details.Comments); -1 ohne.</summary>
    AnchorComment: Integer;
    /// <summary>Fortschritt in der Kopfzeile ("3/5"; '' ohne Checkliste oder ohne Checklists).</summary>
    ProgressText: string;
    /// <summary>Fortschritt der Akzeptanzkriterien (#3640) in der Kopfzeile ("1/3"; '' ohne).</summary>
    AcceptanceText: string;
    /// <summary>Doku-Fläche mit dem ersten Kästchen der Akzeptanzkriterien; nil ohne.</summary>
    AcceptanceBox: TAtlasIssueDocBox;
    /// <summary>„Punkt hinzufügen …“ je Textfeld mit Akzeptanzkriterien; verborgen mit ChecklistReadOnly.</summary>
    FieldTasks: TArray<TAtlasIssueFieldTaskLink>;
    /// <summary>Textfeld zur Zeile „Punkt hinzufügen …“ ASender; '' ohne.</summary>
    function FieldOf(ASender: TObject): string;
    /// <summary>Adressen aller Bilder, die noch keine Grafik haben.</summary>
    function MissingImages: TArray<string>;
  end;

implementation

{ TAtlasIssueFrameContent }

function TAtlasIssueFrameContent.FieldOf(ASender: TObject): string;
var
  mLine: TAtlasIssueFieldTaskLink;
begin
  Result := '';
  for mLine in FieldTasks do
  begin
    if mLine.Link = ASender then
    begin
      Result := mLine.Field;
    end;
  end;
end;

function TAtlasIssueFrameContent.MissingImages: TArray<string>;
var
  mImage: TAtlasIssueImageBox;
begin
  Result := nil;
  for mImage in Images do
  begin
    if (mImage.Url <> '') and (mImage.Graphic = nil) then
    begin
      Result := Result + [mImage.Url];
    end;
  end;
end;

end.
