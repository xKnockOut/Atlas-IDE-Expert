/// <summary>Ablauf hinter einem andockbaren Fenster: Verbindung zum Frame und verfallende Ergebnisse.</summary>
/// <remarks>
/// Ein Modul führt den Ablauf eines Fensters (TAtlasFrameDock) in einer Ableitung von TAtlasDockSession:
/// - Den Frame gibt die IDE mit dem Fenster frei, deshalb fragt der Ablauf jedes Mal danach (CurrentFrame).
/// - Jeder neue Lauf zählt weiter (NextRun); ein Ergebnis aus dem Hintergrund gilt nur, solange Current es sagt.
/// - Nach Close erreicht nichts mehr das Fenster (Regel 3 für Module). Der Ablauf selbst lebt, bis das letzte Ergebnis
///   da ist.
/// Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Windows.DockSession;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasDockRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Zugang zum laufenden Ablauf eines Fensters.</summary>
  IAtlasDockSession = interface
    ['{5B8E4F17-0C6D-4A92-B3E5-9D71F2A8C046}']
    /// <summary>Verbindet den neuen Frame AFrame mit dem Ablauf und zeigt den Stand.</summary>
    procedure Wire(AFrame: TCustomFrame);
    /// <summary>Hört auf: löst den Frame, spätere Ergebnisse verfallen.</summary>
    procedure Close;
    /// <summary>Holt die Daten, wenn seit dem Start noch nichts geholt wurde.</summary>
    procedure EnsureData;
  end;

  /// <summary>Gemeinsamer Teil der Abläufe.</summary>
  TAtlasDockSession = class abstract(TInterfacedObject)
  private
    FClosed: Boolean;
    FRunCount: Integer;
  protected
    /// <summary>Frame des Fensters laut den Diensten des Ablaufs; nil ohne.</summary>
    function CurrentFrame: TCustomFrame; virtual; abstract;
    /// <summary>Setzt die Rückrufe in AFrame und zeigt den Stand.</summary>
    procedure Attach(AFrame: TCustomFrame); virtual; abstract;
    /// <summary>Löst die Rückrufe von AFrame (nil ohne Fenster) und gibt die Dienste frei.</summary>
    procedure Detach(AFrame: TCustomFrame); virtual; abstract;
    /// <summary>Frame des Fensters; nil ohne oder nach Close.</summary>
    function LiveFrame: TCustomFrame;
    /// <summary>Beginnt einen neuen Lauf; Ergebnisse der früheren verfallen.</summary>
    procedure NextRun;
    /// <summary>Gilt ein Ergebnis aus dem Lauf ARun noch?</summary>
    function Current(ARun: Integer): Boolean;
    /// <summary>Nummer des laufenden Laufs; 0 vor dem ersten.</summary>
    property RunCount: Integer read FRunCount;
  public
    /// <summary>Wie IAtlasDockSession.Wire.</summary>
    procedure Wire(AFrame: TCustomFrame);
    /// <summary>Wie IAtlasDockSession.Close.</summary>
    procedure Close;
    /// <summary>Beendet den Ablauf ASession (nil ohne) und gibt danach sein Fenster ADock frei.</summary>
    class procedure Release(const ASession: IAtlasDockSession; var ADock: TAtlasFrameDock); static;
    /// <summary>Setzt das IDE-Thema im Fenster ADock neu; nichts bei nil.</summary>
    class procedure ApplyTheme(ADock: TAtlasFrameDock); static;
  end;

implementation

{ TAtlasDockSession }

function TAtlasDockSession.LiveFrame: TCustomFrame;
begin
  Result := nil;
  if not FClosed then
  begin
    Result := CurrentFrame;
  end;
end;

procedure TAtlasDockSession.NextRun;
begin
  Inc(FRunCount);
end;

function TAtlasDockSession.Current(ARun: Integer): Boolean;
begin
  Result := not FClosed and (ARun = FRunCount);
end;

procedure TAtlasDockSession.Wire(AFrame: TCustomFrame);
begin
  if not FClosed then
  begin
    Attach(AFrame);
  end;
end;

procedure TAtlasDockSession.Close;
var
  mFrame: TCustomFrame;
begin
  if not FClosed then
  begin
    mFrame := CurrentFrame;
    FClosed := True;
    Detach(mFrame);
  end;
end;

class procedure TAtlasDockSession.Release(const ASession: IAtlasDockSession; var ADock: TAtlasFrameDock);
begin
  if ASession <> nil then
  begin
    ASession.Close;
  end;
  FreeAndNil(ADock);
end;

class procedure TAtlasDockSession.ApplyTheme(ADock: TAtlasFrameDock);
begin
  if ADock <> nil then
  begin
    ADock.ApplyTheme;
  end;
end;

end.
