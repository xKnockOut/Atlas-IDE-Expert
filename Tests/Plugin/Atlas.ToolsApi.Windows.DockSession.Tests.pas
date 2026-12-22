/// <summary>Ablauf hinter einem andockbaren Fenster (TAtlasDockSession).</summary>
unit Atlas.ToolsApi.Windows.DockSession.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.ToolsApi.Windows.DockSession;

type
  /// <summary>Ablauf, der seine Aufrufe mitschreibt.</summary>
  TFakeDockSession = class(TAtlasDockSession, IAtlasDockSession)
  public
    /// <summary>Frame des Fensters.</summary>
    Window: TCustomFrame;
    /// <summary>Aufrufe: „attach|“, „detach|“, „detach ohne|“.</summary>
    Calls: string;
    function CurrentFrame: TCustomFrame; override;
    procedure Attach(AFrame: TCustomFrame); override;
    procedure Detach(AFrame: TCustomFrame); override;
    procedure EnsureData;
    /// <summary>Neuer Lauf; liefert seine Nummer.</summary>
    function Start: Integer;
    /// <summary>Gilt der Lauf ARun noch?</summary>
    function Valid(ARun: Integer): Boolean;
    /// <summary>Hat der Ablauf ein Fenster?</summary>
    function HasWindow: Boolean;
  end;

  /// <summary>TAtlasDockSession.</summary>
  [TestFixture]
  TAtlasDockSessionTests = class
  private
    FFrame: TFrame;
    FSession: TFakeDockSession;
    FSessionRef: IAtlasDockSession;
  public
    /// <summary>Ablauf mit einem Frame.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Ablauf und Frame frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein neuer Lauf lässt das Ergebnis des früheren verfallen.</summary>
    [Test]
    procedure NextRunExpiresEarlier;
    /// <summary>Close löst den Frame einmal; danach gibt es weder Fenster noch gültige Ergebnisse, und ein neuer Frame
    /// wird nicht mehr verbunden.</summary>
    [Test]
    procedure CloseCutsTheWindow;
    /// <summary>Ohne Fenster gibt Close trotzdem die Dienste frei.</summary>
    [Test]
    procedure CloseWithoutWindow;
    /// <summary>Release beendet den Ablauf auch ohne Fenster; ohne beides geschieht nichts.</summary>
    [Test]
    procedure ReleaseClosesSession;
  end;

implementation

uses
  System.SysUtils,
  Atlas.ToolsApi.Windows.FrameDock;

{ TFakeDockSession }

function TFakeDockSession.CurrentFrame: TCustomFrame;
begin
  Result := Window;
end;

procedure TFakeDockSession.Attach(AFrame: TCustomFrame);
begin
  Calls := Calls + 'attach|';
end;

procedure TFakeDockSession.Detach(AFrame: TCustomFrame);
begin
  if AFrame <> nil then
  begin
    Calls := Calls + 'detach|';
  end
  else
  begin
    Calls := Calls + 'detach ohne|';
  end;
end;

procedure TFakeDockSession.EnsureData;
begin
  Calls := Calls + 'data|';
end;

function TFakeDockSession.Start: Integer;
begin
  NextRun;
  Result := RunCount;
end;

function TFakeDockSession.Valid(ARun: Integer): Boolean;
begin
  Result := Current(ARun);
end;

function TFakeDockSession.HasWindow: Boolean;
begin
  Result := LiveFrame <> nil;
end;

{ TAtlasDockSessionTests }

procedure TAtlasDockSessionTests.Setup;
begin
  FFrame := TFrame.Create(nil);
  FSession := TFakeDockSession.Create;
  FSessionRef := FSession;
  FSession.Window := FFrame;
end;

procedure TAtlasDockSessionTests.TearDown;
begin
  FSession.Calls := '';
  FSessionRef := nil;
  FreeAndNil(FFrame);
end;

procedure TAtlasDockSessionTests.NextRunExpiresEarlier;
var
  mFirst: Integer;
begin
  Assert.AreEqual(0, FSession.RunCount);
  mFirst := FSession.Start;
  Assert.IsTrue(FSession.Valid(mFirst));
  FSession.Start;
  Assert.IsFalse(FSession.Valid(mFirst));
end;

procedure TAtlasDockSessionTests.CloseCutsTheWindow;
var
  mRun: Integer;
begin
  FSessionRef.Wire(FFrame);
  mRun := FSession.Start;
  Assert.IsTrue(FSession.HasWindow);
  FSessionRef.Close;
  FSessionRef.Close;
  FSessionRef.Wire(FFrame);
  Assert.AreEqual('attach|detach|', FSession.Calls);
  Assert.IsFalse(FSession.HasWindow);
  Assert.IsFalse(FSession.Valid(mRun));
end;

procedure TAtlasDockSessionTests.CloseWithoutWindow;
begin
  FSession.Window := nil;
  FSessionRef.Close;
  Assert.AreEqual('detach ohne|', FSession.Calls);
end;

procedure TAtlasDockSessionTests.ReleaseClosesSession;
var
  mDock: TAtlasFrameDock;
begin
  mDock := nil;
  TAtlasDockSession.Release(nil, mDock);
  Assert.AreEqual('', FSession.Calls);
  TAtlasDockSession.Release(FSessionRef, mDock);
  Assert.AreEqual('detach|', FSession.Calls);
  TAtlasDockSession.ApplyTheme(mDock);
  Assert.IsTrue(mDock = nil);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDockSessionTests);

end.
