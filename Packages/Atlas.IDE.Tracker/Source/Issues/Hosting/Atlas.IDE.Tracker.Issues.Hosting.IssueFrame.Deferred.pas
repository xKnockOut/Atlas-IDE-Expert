/// <summary>Wünsche im Fenster „Atlas-Issue“, die erst nach dem auslösenden Klick laufen dürfen.</summary>
/// <remarks>
/// Wünsche im Fenster „Atlas-Issue“ (#1264), die erst nach dem auslösenden Klick laufen dürfen: Neuaufbau (ältere
/// Kommentare aufklappen), verknüpftes oder im Text genanntes (#2645) Issue öffnen, Kästchen der Checkliste melden
/// und „Punkt hinzufügen …“ melden (#1273), „Unteraufgabe anlegen …“ und „Verknüpfen …“ melden (#1279), Wünsche zu
/// Tests der Checkliste (#2644) und „Neu zusammenfassen“ melden (#2462), Klicks in der Tag-Zeile (#3803). Auch das
/// Menü eines Punkts (#2644) und die Auswahl der Reaktionen (#2457) öffnen erst danach. Sie ersetzen den Inhalt samt
/// dem Steuerelement des Klicks, oder ein anderer tut es, solange ihr Dialog offen ist; deshalb merken, eine Nachricht
/// an das Fenster schicken und in deren Handler mit Run ausführen. Mit dem Fenster verfällt die Nachricht.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Deferred;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Gemerkte Wünsche bis zur Nachricht AMessage an AWindow; gehört AWindow.</summary>
  TAtlasIssueDeferred = class(TComponent)
  private
    FWindow: TWinControl;
    FMessage: Cardinal;
    FRebuild: Boolean;
    FLink: TAtlasTrackerLink;
    FHasLink: Boolean;
    /// <summary>Ziel einer Issue-Kennung im Text (#2645); '' ohne.</summary>
    FUrl: string;
    FTask: Integer;
    FAddTask: Boolean;
    /// <summary>Kästchen FFieldTask im Textfeld FTaskField (#3640); -1 ohne.</summary>
    FTaskField: string;
    FFieldTask: Integer;
    /// <summary>Textfeld für „Punkt hinzufügen …“ (#3640); '' ohne.</summary>
    FAddField: string;
    FCreateSubtask: Boolean;
    FAddLink: Boolean;
    FSummarize: Boolean;
    /// <summary>Wunsch zu einem Test der Checkliste (#2644), gültig mit FHasTaskTest.</summary>
    FTaskTest: TAtlasChecklistTestRequest;
    FHasTaskTest: Boolean;
    /// <summary>Klick in der Tag-Zeile (#3803), gültig mit FHasTag.</summary>
    FTag: TAtlasIssueTagRequest;
    FHasTag: Boolean;
    /// <summary>Menü zeigen; nil ohne.</summary>
    FMenu: TProc;
    /// <summary>Nachricht schicken; ohne Fenster bleibt der Wunsch bis zur nächsten.</summary>
    procedure Post;
    /// <summary>Gemerktes Issue (Verknüpfung bzw. Kennung im Text) an AEvents melden und vergessen.</summary>
    procedure RunOpen(const AEvents: TAtlasIssueViewEvents);
    /// <summary>Gemerkte Wünsche zur Checkliste an AEvents melden und vergessen.</summary>
    procedure RunTasks(const AEvents: TAtlasIssueViewEvents);
    /// <summary>Gemerkte Wünsche zu Textfeldern (#3640) an AEvents melden und vergessen.</summary>
    procedure RunFieldTasks(const AEvents: TAtlasIssueViewEvents);
    /// <summary>Gemerkten Klick der Tag-Zeile an AEvents melden und vergessen.</summary>
    procedure RunTag(const AEvents: TAtlasIssueViewEvents);
  public
    /// <summary>Wünsche über die Nachricht AMessage an das Fenster AWindow.</summary>
    constructor Create(AWindow: TWinControl; AMessage: Cardinal); reintroduce;
    /// <summary>Inhalt neu aufbauen.</summary>
    procedure Rebuild;
    /// <summary>Verknüpftes Issue öffnen (Events.OpenLink).</summary>
    procedure OpenLink(const ALink: TAtlasTrackerLink);
    /// <summary>Issue-Kennung im Text öffnen (Events.OpenUrl, #2645).</summary>
    procedure OpenUrl(const AUrl: string);
    /// <summary>Kästchen AIndex der Beschreibung melden (Events.ToggleTask).</summary>
    procedure ToggleTask(AIndex: Integer);
    /// <summary>„Punkt hinzufügen …“ melden (Events.AddTask).</summary>
    procedure AddTask;
    /// <summary>Kästchen AIndex im Textfeld AField melden (Events.ToggleFieldTask, #3640).</summary>
    procedure ToggleFieldTask(const AField: string; AIndex: Integer);
    /// <summary>„Punkt hinzufügen …“ im Textfeld AField melden (Events.AddFieldTask, #3640).</summary>
    procedure AddFieldTask(const AField: string);
    /// <summary>„Unteraufgabe anlegen …“ melden (Events.CreateSubtask, #1279).</summary>
    procedure CreateSubtask;
    /// <summary>„Verknüpfen …“ melden (Events.AddLink, #1279).</summary>
    procedure AddLink;
    /// <summary>Wunsch ARequest zu einem Test der Checkliste melden (Events.TaskTest, #2644).</summary>
    procedure TaskTest(const ARequest: TAtlasChecklistTestRequest);
    /// <summary>Menü eines Punkts (#2644) bzw. Auswahl der Reaktionen (#2457) mit AShow zeigen.</summary>
    procedure ShowMenu(const AShow: TProc);
    /// <summary>„Neu zusammenfassen“ melden (Events.Summarize, #2462).</summary>
    procedure Summarize;
    /// <summary>Klick ARequest der Tag-Zeile melden (Events.Tag, #3803).</summary>
    procedure TagRow(const ARequest: TAtlasIssueTagRequest);
    /// <summary>Gemerkte Wünsche ausführen und vergessen: erst ARebuild, dann die Meldungen an AEvents, zuletzt das
    /// Menü.</summary>
    procedure Run(const AEvents: TAtlasIssueViewEvents; const ARebuild: TProc);
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Calls.Optional;

/// <summary>AWish vergessen und, war er gesetzt, AEvent melden. Vorher vergessen: Dialoge lassen Nachrichten zu und
/// damit den nächsten Aufruf von Run.</summary>
procedure RunWish(var AWish: Boolean; const AEvent: TProc);
var
  mWish: Boolean;
begin
  mWish := AWish;
  AWish := False;
  if mWish then
  begin
    TAtlasCalls.Call(AEvent);
  end;
end;

{ TAtlasIssueDeferred }

constructor TAtlasIssueDeferred.Create(AWindow: TWinControl; AMessage: Cardinal);
begin
  inherited Create(AWindow);
  FWindow := AWindow;
  FMessage := AMessage;
  FTask := -1;
  FFieldTask := -1;
end;

procedure TAtlasIssueDeferred.Post;
begin
  if FWindow.HandleAllocated then
  begin
    PostMessage(FWindow.Handle, FMessage, 0, 0);
  end;
end;

procedure TAtlasIssueDeferred.Rebuild;
begin
  FRebuild := True;
  Post;
end;

procedure TAtlasIssueDeferred.OpenLink(const ALink: TAtlasTrackerLink);
begin
  FLink := ALink;
  FHasLink := True;
  Post;
end;

procedure TAtlasIssueDeferred.OpenUrl(const AUrl: string);
begin
  FUrl := AUrl;
  Post;
end;

procedure TAtlasIssueDeferred.ToggleTask(AIndex: Integer);
begin
  FTask := AIndex;
  Post;
end;

procedure TAtlasIssueDeferred.AddTask;
begin
  FAddTask := True;
  Post;
end;

procedure TAtlasIssueDeferred.ToggleFieldTask(const AField: string; AIndex: Integer);
begin
  FTaskField := AField;
  FFieldTask := AIndex;
  Post;
end;

procedure TAtlasIssueDeferred.AddFieldTask(const AField: string);
begin
  FAddField := AField;
  Post;
end;

procedure TAtlasIssueDeferred.CreateSubtask;
begin
  FCreateSubtask := True;
  Post;
end;

procedure TAtlasIssueDeferred.AddLink;
begin
  FAddLink := True;
  Post;
end;

procedure TAtlasIssueDeferred.TaskTest(const ARequest: TAtlasChecklistTestRequest);
begin
  FTaskTest := ARequest;
  FHasTaskTest := True;
  Post;
end;

procedure TAtlasIssueDeferred.ShowMenu(const AShow: TProc);
begin
  FMenu := AShow;
  Post;
end;

procedure TAtlasIssueDeferred.Summarize;
begin
  FSummarize := True;
  Post;
end;

procedure TAtlasIssueDeferred.TagRow(const ARequest: TAtlasIssueTagRequest);
begin
  FTag := ARequest;
  FHasTag := True;
  Post;
end;

procedure TAtlasIssueDeferred.RunOpen(const AEvents: TAtlasIssueViewEvents);
var
  mUrl: string;
begin
  if FHasLink then
  begin
    FHasLink := False;
    if Assigned(AEvents.OpenLink) then
    begin
      AEvents.OpenLink(FLink);
    end;
  end;
  mUrl := FUrl;
  FUrl := '';
  if (mUrl <> '') and Assigned(AEvents.OpenUrl) then
  begin
    AEvents.OpenUrl(mUrl);
  end;
end;

procedure TAtlasIssueDeferred.RunTasks(const AEvents: TAtlasIssueViewEvents);
var
  mTask: Integer;
  mRequest: TAtlasChecklistTestRequest;
  mHasRequest: Boolean;
begin
  mTask := FTask;
  FTask := -1;
  if (mTask >= 0) and Assigned(AEvents.ToggleTask) then
  begin
    AEvents.ToggleTask(mTask);
  end;
  RunWish(FAddTask, AEvents.AddTask);
  // Vor dem Aufruf vergessen: „Tests wählen“ ist modal und lässt Nachrichten zu.
  mRequest := FTaskTest;
  mHasRequest := FHasTaskTest;
  FHasTaskTest := False;
  if mHasRequest and Assigned(AEvents.TaskTest) then
  begin
    AEvents.TaskTest(mRequest);
  end;
end;

procedure TAtlasIssueDeferred.RunFieldTasks(const AEvents: TAtlasIssueViewEvents);
var
  mTask: Integer;
  mField: string;
begin
  mTask := FFieldTask;
  FFieldTask := -1;
  if (mTask >= 0) and Assigned(AEvents.ToggleFieldTask) then
  begin
    AEvents.ToggleFieldTask(FTaskField, mTask);
  end;
  // Vor dem Aufruf vergessen: Die Frage nach dem Text ist modal und lässt Nachrichten zu.
  mField := FAddField;
  FAddField := '';
  if (mField <> '') and Assigned(AEvents.AddFieldTask) then
  begin
    AEvents.AddFieldTask(mField);
  end;
end;

procedure TAtlasIssueDeferred.RunTag(const AEvents: TAtlasIssueViewEvents);
var
  mHas: Boolean;
begin
  // Vor dem Aufruf vergessen: „Tag setzen“ ist modal und lässt Nachrichten zu.
  mHas := FHasTag;
  FHasTag := False;
  if mHas and Assigned(AEvents.Tag) then
  begin
    AEvents.Tag(FTag);
  end;
end;

procedure TAtlasIssueDeferred.Run(const AEvents: TAtlasIssueViewEvents; const ARebuild: TProc);
var
  mMenu: TProc;
begin
  if FRebuild then
  begin
    FRebuild := False;
    ARebuild();
  end;
  RunOpen(AEvents);
  RunTasks(AEvents);
  RunFieldTasks(AEvents);
  RunTag(AEvents);
  RunWish(FCreateSubtask, AEvents.CreateSubtask);
  RunWish(FAddLink, AEvents.AddLink);
  RunWish(FSummarize, AEvents.Summarize);
  // Ganz zuletzt: Solange das Menü offen ist, laufen weitere Nachrichten.
  mMenu := FMenu;
  FMenu := nil;
  TAtlasCalls.Call(mMenu);
end;

end.
