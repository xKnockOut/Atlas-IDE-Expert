unit Atlas.Plugin.Editor.NoticeFlow.Tests;

// Ablauf der Hinweisleisten (#4310): Ein Klick läuft genau einmal, auch wenn der Befehl eine Rückfrage zeigt; beim
// Wechsel zu einer Datei ohne Hinweis verschwindet die Leiste.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.NoticeFlow;

type
  [TestFixture]
  TAtlasNoticeFlowTests = class
  private
    FFlow: TAtlasNoticeFlow;
    /// <summary>Ausgeführte Klicks und gezeigte Leisten, mit „;“ getrennt.</summary>
    FTrace: string;
    /// <summary>Takt zur Datei AFileName.</summary>
    procedure Tick(const AFileName: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Klick wartet auf den Takt und läuft nur beim ersten.</summary>
    [Test]
    procedure ClickRunsOnceOnTheNextTick;
    /// <summary>Takte während einer Rückfrage des Befehls führen den Klick nicht noch einmal aus.</summary>
    [Test]
    procedure TickDuringTheCommandDoesNotRepeatTheClick;
    /// <summary>Der Klick behält den Hinweis, auf den geklickt wurde, auch wenn inzwischen eine andere Datei vorn
    /// ist.</summary>
    [Test]
    procedure ClickKeepsItsNotice;
    /// <summary>Datei ohne Hinweis: Leiste weg; zurück: wieder da.</summary>
    [Test]
    procedure BarFollowsTheFile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.NoticeBar;

{ TAtlasNoticeFlowTests }

procedure TAtlasNoticeFlowTests.Setup;
begin
  FTrace := '';
  FFlow := TAtlasNoticeFlow.Create(
    function(const AFileName: string; out AView: TAtlasNoticeView): Boolean
    begin
      AView := Default(TAtlasNoticeView);
      AView.Key := AFileName;
      Result := AFileName <> 'Ohne.pas';
    end,
    procedure(const AKey: string; AButton: Integer)
    begin
      FTrace := FTrace + Format('Klick %s %d;', [AKey, AButton]);
      if AButton = 7 then
      begin
        // Rückfrage des Befehls: Der Zeitgeber läuft weiter.
        FFlow.RunClick;
      end;
    end);
end;

procedure TAtlasNoticeFlowTests.TearDown;
begin
  FreeAndNil(FFlow);
  FTrace := '';
end;

procedure TAtlasNoticeFlowTests.Tick(const AFileName: string);
begin
  FFlow.RunClick;
  FFlow.Refresh(AFileName,
    procedure(const AView: TAtlasNoticeView)
    begin
      FTrace := FTrace + AView.Key + ';';
    end,
    procedure
    begin
      FTrace := FTrace + 'weg;';
    end);
end;

procedure TAtlasNoticeFlowTests.ClickRunsOnceOnTheNextTick;
begin
  FFlow.Clicked('A.pas', 0);
  Assert.AreEqual('', FTrace, 'nicht im Klick selbst');
  Tick('A.pas');
  Tick('A.pas');
  Assert.AreEqual('Klick A.pas 0;A.pas;A.pas;', FTrace);
end;

procedure TAtlasNoticeFlowTests.TickDuringTheCommandDoesNotRepeatTheClick;
begin
  FFlow.Clicked('A.pas', 7);
  FFlow.RunClick;
  Assert.AreEqual('Klick A.pas 7;', FTrace);
end;

procedure TAtlasNoticeFlowTests.ClickKeepsItsNotice;
begin
  FFlow.Clicked('A.pas', 1);
  Tick('B.pas');
  Assert.AreEqual('Klick A.pas 1;B.pas;', FTrace);
end;

procedure TAtlasNoticeFlowTests.BarFollowsTheFile;
begin
  Tick('A.pas');
  Tick('Ohne.pas');
  Tick('A.pas');
  Assert.AreEqual('A.pas;weg;A.pas;', FTrace);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoticeFlowTests);

end.
