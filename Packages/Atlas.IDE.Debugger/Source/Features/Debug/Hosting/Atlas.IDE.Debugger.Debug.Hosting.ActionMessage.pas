/// <summary>Zeile der Meldungsansicht, die beim Doppelklick eine Aktion ausführt („Issue anlegen …“).</summary>
/// <remarks>
/// Zeile der Meldungsansicht, die beim Doppelklick eine Aktion ausführt (#2643): „Issue anlegen …“ unter einem Stapel
/// des Laufzeitberichts. Die Zeile hat keine Stelle im Quelltext; der einfache Klick tut nichts. Die Meldungsansicht
/// hält das Objekt, bis die Zeile verschwindet: Der Aufrufer entfernt seine Gruppe vor dem Entladen des Moduls. Die
/// Aktion läuft erst, wenn die Meldungsansicht den Doppelklick verarbeitet hat: Sie darf einen modalen Dialog öffnen
/// oder die Zeile selbst entfernen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ActionMessage;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark;

type
  TAtlasDebugActionMessage = class(TInterfacedObject, IOTACustomMessage, IOTACustomMessage50, IOTACustomMessage100)
  private
    FText: string;
    FMark: IAtlasDebugLifeMark;
    FOnRun: TProc;
  public
    /// <summary>Zeile AText; ein Doppelklick reiht AOnRun im Hauptthread ein, solange AMark gilt: Die Zeile steht
    /// auch nach dem Abmelden des Moduls noch in der Ansicht.</summary>
    constructor Create(const AMark: IAtlasDebugLifeMark; const AText: string; const AOnRun: TProc);
    { IOTACustomMessage }
    /// <summary>Ohne Stelle: 0.</summary>
    function GetColumnNumber: Integer;
    /// <summary>Ohne Stelle: leer.</summary>
    function GetFileName: string;
    /// <summary>Ohne Stelle: 0.</summary>
    function GetLineNumber: Integer;
    /// <summary>Text der Zeile.</summary>
    function GetLineText: string;
    /// <summary>Keine Hilfe zur Zeile.</summary>
    procedure ShowHelp;
    { IOTACustomMessage50 }
    /// <summary>Keine Untermeldungen: 0.</summary>
    function GetChildCount: Integer;
    /// <summary>Keine Untermeldungen: nil.</summary>
    function GetChild(Index: Integer): IOTACustomMessage50;
    { IOTACustomMessage100 }
    /// <summary>Der Doppelklick geht immer an GotoSource; die IDE soll nichts selbst öffnen.</summary>
    function CanGotoSource(var DefaultHandling: Boolean): Boolean;
    /// <summary>Einfacher Klick: nichts.</summary>
    procedure TrackSource(var DefaultHandling: Boolean);
    /// <summary>Doppelklick: reiht die Aktion ein.</summary>
    procedure GotoSource(var DefaultHandling: Boolean);
  end;

implementation

{ TAtlasDebugActionMessage }

constructor TAtlasDebugActionMessage.Create(const AMark: IAtlasDebugLifeMark; const AText: string; const AOnRun: TProc);
begin
  inherited Create;
  FMark := AMark;
  FText := AText;
  FOnRun := AOnRun;
end;

function TAtlasDebugActionMessage.GetColumnNumber: Integer;
begin
  Result := 0;
end;

function TAtlasDebugActionMessage.GetFileName: string;
begin
  Result := '';
end;

function TAtlasDebugActionMessage.GetLineNumber: Integer;
begin
  Result := 0;
end;

function TAtlasDebugActionMessage.GetLineText: string;
begin
  Result := FText;
end;

procedure TAtlasDebugActionMessage.ShowHelp;
begin
  // Keine Hilfe zur Zeile.
end;

function TAtlasDebugActionMessage.GetChildCount: Integer;
begin
  Result := 0;
end;

function TAtlasDebugActionMessage.GetChild(Index: Integer): IOTACustomMessage50;
begin
  Result := nil;
end;

function TAtlasDebugActionMessage.CanGotoSource(var DefaultHandling: Boolean): Boolean;
begin
  DefaultHandling := False;
  Result := True;
end;

procedure TAtlasDebugActionMessage.TrackSource(var DefaultHandling: Boolean);
begin
  // Ohne Stelle gibt es nichts zu zeigen.
  DefaultHandling := False;
end;

procedure TAtlasDebugActionMessage.GotoSource(var DefaultHandling: Boolean);
begin
  DefaultHandling := False;
  // Erst nach diesem Aufruf der Meldungsansicht.
  if Assigned(FOnRun) then
  begin
    TAtlasDebugLifeMark.Later(FMark, FOnRun);
  end;
end;

end.
