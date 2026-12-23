/// <summary>Tests der aufgeschobenen Wünsche im Fenster „Atlas-Issue“: jeder läuft genau einmal.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Deferred.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Deferred;

type
  /// <summary>Tests von TAtlasIssueDeferred ohne Fenster: Run steht für die Nachricht.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueDeferredTests = class
  private
    /// <summary>Gehört den Wünschen; legt kein Fenster an.</summary>
    FWindow: TPanel;
    /// <summary>Geprüfte Wünsche.</summary>
    FDeferred: TAtlasIssueDeferred;
    /// <summary>Meldungen mitgeschrieben.</summary>
    FCalls: string;
    /// <summary>Meldungen landen in FCalls; „Punkt hinzufügen“ und „Neu zusammenfassen“ sind modal: Währenddessen
    /// kommt der Klick auf einen Test an.</summary>
    function Events: TAtlasIssueViewEvents;
    /// <summary>Ein Wunsch zu einem Test und seine Nachricht, während ein Dialog offen ist.</summary>
    procedure ClickWhileModal;
  public
    /// <summary>Wünsche an einer Fläche ohne Fenster.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Fläche samt Wünschen frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Kommt während „Punkt hinzufügen …“ eine Nachricht an, geht der Dialog nicht noch einmal auf.</summary>
    [Test]
    procedure AddTaskRunsOnce;
    /// <summary>Ebenso bei der Rückfrage von „Neu zusammenfassen“.</summary>
    [Test]
    procedure SummarizeRunsOnce;
    /// <summary>Ein ausgeführter Wunsch ist vergessen.</summary>
    [Test]
    procedure NothingIsLeftAfterRun;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

/// <summary>Neuaufbau, der hier nie verlangt wird.</summary>
procedure NoRebuild;
begin
  Assert.Fail('Neuaufbau nicht verlangt');
end;

{ TAtlasIssueDeferredTests }

procedure TAtlasIssueDeferredTests.Setup;
begin
  FCalls := '';
  FWindow := TPanel.Create(nil);
  FDeferred := TAtlasIssueDeferred.Create(FWindow, 0);
end;

procedure TAtlasIssueDeferredTests.TearDown;
begin
  FDeferred := nil;
  FreeAndNil(FWindow);
  FCalls := '';
end;

procedure TAtlasIssueDeferredTests.ClickWhileModal;
begin
  FDeferred.TaskTest(Default(TAtlasChecklistTestRequest));
  FDeferred.Run(Events, NoRebuild);
end;

function TAtlasIssueDeferredTests.Events: TAtlasIssueViewEvents;
begin
  Result := Default(TAtlasIssueViewEvents);
  Result.AddTask :=
    procedure
    begin
      FCalls := FCalls + 'neu;';
      // Zwei genügen als Beleg; ohne Grenze liefe der Fehler endlos.
      if FCalls.CountChar('n') < 2 then
      begin
        ClickWhileModal;
      end;
    end;
  Result.Summarize :=
    procedure
    begin
      FCalls := FCalls + 'kurz;';
      if FCalls.CountChar('k') < 2 then
      begin
        ClickWhileModal;
      end;
    end;
  Result.TaskTest :=
    procedure(ARequest: TAtlasChecklistTestRequest)
    begin
      FCalls := FCalls + 'Test;';
    end;
end;

procedure TAtlasIssueDeferredTests.AddTaskRunsOnce;
begin
  FDeferred.AddTask;
  FDeferred.Run(Events, NoRebuild);
  Assert.AreEqual('neu;Test;', FCalls);
end;

procedure TAtlasIssueDeferredTests.SummarizeRunsOnce;
begin
  FDeferred.Summarize;
  FDeferred.Run(Events, NoRebuild);
  Assert.AreEqual('kurz;Test;', FCalls);
end;

procedure TAtlasIssueDeferredTests.NothingIsLeftAfterRun;
begin
  FDeferred.AddTask;
  FDeferred.Run(Events, NoRebuild);
  FCalls := '';
  FDeferred.Run(Events, NoRebuild);
  Assert.AreEqual('', FCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueDeferredTests);

end.
