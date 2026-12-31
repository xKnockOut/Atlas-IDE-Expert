/// <summary>Ablauf hinter dem Fenster „Atlas-Lokaler Verlauf“ (#4005): verbindet den Frame mit Leser und
/// Befehlen.</summary>
/// <remarks>
/// Hosting.Reader liest und hält den Zustand, Hosting.Actions vergleicht, setzt Marken und nimmt zurück; beide melden
/// jede Änderung hierher, und der Frame zeigt sie. Den Frame gibt die IDE mit dem Fenster frei; ein neuer bekommt den
/// letzten Stand. Gelesen wird nur, solange das Fenster zu sehen ist. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Session;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.ToolsApi.Windows.Contract.DockSession,
  Atlas.ToolsApi.Windows.DockSession,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Actions,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Frame,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Reader,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services;

type
  /// <summary>Zugang zum laufenden Ablauf.</summary>
  IAtlasLocalHistorySession = interface(IAtlasDockSession)
    ['{E3A5C7B1-60D4-4C1B-9B57-2F7A8D64C0E9}']
    /// <summary>Verbindet den neuen Frame AFrame mit dem Ablauf und zeigt den Stand.</summary>
    procedure Wire(AFrame: TCustomFrame);
  end;

  /// <summary>Ablauf des Fensters.</summary>
  TAtlasLocalHistorySession = class(TAtlasDockSession, IAtlasDockSession, IAtlasLocalHistorySession)
  private
    FFrame: TFunc<TAtlasLocalHistoryFrame>;
    FReader: IAtlasLocalHistoryReader;
    FActions: IAtlasLocalHistoryActions;
    /// <summary>Rückrufe des Fensters.</summary>
    function Handlers: TAtlasLocalHistoryHandlers;
    /// <summary>Zeigt den Zustand des Lesers.</summary>
    procedure Show;
    /// <summary>Liest neu, auch ungespeicherte Puffer; ein Fenster, das gerade zum ersten Mal liest, macht nur
    /// weiter.</summary>
    procedure EnsureData;
  protected
    /// <inheritdoc/>
    function CurrentFrame: TCustomFrame; override;
    /// <inheritdoc/>
    procedure Attach(AFrame: TCustomFrame); override;
    /// <inheritdoc/>
    procedure Detach(AFrame: TCustomFrame); override;
  public
    /// <summary>Ablauf mit den Diensten AServices, noch ohne Fenster; AFrame liefert dessen Frame, nil ohne.</summary>
    constructor Create(const AServices: TAtlasLocalHistoryWindowServices; const AFrame: TFunc<TAtlasLocalHistoryFrame>);
  end;

implementation

uses
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View;

{ TAtlasLocalHistorySession }

constructor TAtlasLocalHistorySession.Create(const AServices: TAtlasLocalHistoryWindowServices;
  const AFrame: TFunc<TAtlasLocalHistoryFrame>);
begin
  inherited Create;
  FFrame := AFrame;
  FReader := TAtlasLocalHistoryReader.Create(AServices,
    procedure
    begin
      Show;
    end);
  FActions := TAtlasLocalHistoryActions.Create(AServices, FReader);
end;

function TAtlasLocalHistorySession.CurrentFrame: TCustomFrame;
begin
  Result := FFrame();
end;

procedure TAtlasLocalHistorySession.Attach(AFrame: TCustomFrame);
begin
  TAtlasLocalHistoryFrame(AFrame).Bind(Handlers);
  TAtlasLocalHistoryFrame(AFrame).ShowView(FReader.View);
  FReader.SetVisible(AFrame.Showing);
end;

procedure TAtlasLocalHistorySession.Detach(AFrame: TCustomFrame);
begin
  if AFrame <> nil then
  begin
    TAtlasLocalHistoryFrame(AFrame).Unbind;
  end;
  FActions.Close;
  FReader.Close;
end;

function TAtlasLocalHistorySession.Handlers: TAtlasLocalHistoryHandlers;
begin
  Result := Default(TAtlasLocalHistoryHandlers);
  Result.Shown :=
    procedure(AVisible: Boolean)
    begin
      FReader.SetVisible(AVisible);
    end;
  Result.Query :=
    procedure(AQuery: TAtlasLocalHistoryQuery)
    begin
      FReader.SetQuery(AQuery);
    end;
  Result.Select :=
    procedure(AEntryId: Integer)
    begin
      FReader.Select(AEntryId);
    end;
  Result.Refresh :=
    procedure
    begin
      FReader.Refresh;
    end;
  Result.Compare :=
    procedure(ARow: TAtlasLocalHistoryFileRow)
    begin
      FActions.Compare(ARow);
    end;
  Result.SetMark :=
    procedure
    begin
      FActions.SetMark;
    end;
  Result.Restore :=
    procedure(AFileName: string)
    begin
      FActions.Restore(AFileName);
    end;
end;

procedure TAtlasLocalHistorySession.Show;
var
  mFrame: TCustomFrame;
begin
  // Der Leser meldet sich schon, während er entsteht.
  mFrame := LiveFrame;
  if (FReader <> nil) and (mFrame <> nil) then
  begin
    TAtlasLocalHistoryFrame(mFrame).ShowView(FReader.View);
  end;
end;

procedure TAtlasLocalHistorySession.EnsureData;
begin
  if FReader.View.Phase <> TAtlasLocalHistoryPhase.Loading then
  begin
    FReader.Refresh;
  end;
end;

end.
