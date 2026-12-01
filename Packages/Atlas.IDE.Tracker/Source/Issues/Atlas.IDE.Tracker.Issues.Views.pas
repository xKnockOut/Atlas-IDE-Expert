unit Atlas.IDE.Tracker.Issues.Views;

// Fenster des Trackers für die Steuerung (#3093): Die Shell legt sie in Hosting an und setzt sie beim Anmelden
// über Use, beim Abmelden leert sie sie wieder. Ohne Fenster (Tests, Server) liefern die Abfragen nil.

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Flow,
  Atlas.IDE.Tracker.Issues.Contract.Prompts;

type
  /// <summary>Fenster des Trackers; nil = keins.</summary>
  TAtlasTrackerWindows = record
    Board: IAtlasBoardWindow;
    Flow: IAtlasFlowWindow;
    /// <summary>Rückfragen und Zwischenablage; nil = stille Fassung (antwortet „Nein“, kopiert nichts).</summary>
    Prompts: IAtlasTrackerPrompts;
  end;

  TAtlasTrackerViews = class
  private class var
    FWindows: TAtlasTrackerWindows;
  public
    /// <summary>Fenster setzen (Shell beim Anmelden) bzw. mit Default(TAtlasTrackerWindows) leeren.</summary>
    class procedure Use(const AWindows: TAtlasTrackerWindows); static;
    /// <summary>Fenster „Atlas-Board“; nil ohne.</summary>
    class function Board: IAtlasBoardWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Board“, falls es existiert; nil ohne Fenster.</summary>
    class function BoardView: IAtlasBoardView; static;
    /// <summary>Fenster „Atlas-Ablauf“; nil ohne.</summary>
    class function Flow: IAtlasFlowWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Ablauf“, falls es existiert; nil ohne Fenster.</summary>
    class function FlowView: IAtlasFlowView; static;
    /// <summary>Rückfragen und Zwischenablage; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Prompts: IAtlasTrackerPrompts; static;
  end;

implementation

type
  /// <summary>Ohne Fenster: keine Abfrage, Antwort „Nein“ bzw. Abbruch.</summary>
  TSilentPrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  public
    function Confirm(const AText: string): Boolean;
    procedure Inform(const AText: string);
    procedure Warn(const AText: string);
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    function AskCiLogin(const AServer: string; var AUser, AToken: string): Boolean;
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    function CopyText(const AText: string): Boolean;
  end;

{ TSilentPrompts }

function TSilentPrompts.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TSilentPrompts.Inform(const AText: string);
begin
  // Ohne Fenster kein Hinweis.
end;

procedure TSilentPrompts.Warn(const AText: string);
begin
  // Ohne Fenster keine Warnung.
end;

function TSilentPrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.AskCiLogin(const AServer: string; var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

{ TAtlasTrackerViews }

class procedure TAtlasTrackerViews.Use(const AWindows: TAtlasTrackerWindows);
begin
  FWindows := AWindows;
end;

class function TAtlasTrackerViews.Board: IAtlasBoardWindow;
begin
  Result := FWindows.Board;
end;

class function TAtlasTrackerViews.BoardView: IAtlasBoardView;
begin
  Result := nil;
  if FWindows.Board <> nil then
  begin
    Result := FWindows.Board.View;
  end;
end;

class function TAtlasTrackerViews.Flow: IAtlasFlowWindow;
begin
  Result := FWindows.Flow;
end;

class function TAtlasTrackerViews.FlowView: IAtlasFlowView;
begin
  Result := nil;
  if FWindows.Flow <> nil then
  begin
    Result := FWindows.Flow.View;
  end;
end;

class function TAtlasTrackerViews.Prompts: IAtlasTrackerPrompts;
begin
  Result := FWindows.Prompts;
  if Result = nil then
  begin
    Result := TSilentPrompts.Create;
  end;
end;

end.
