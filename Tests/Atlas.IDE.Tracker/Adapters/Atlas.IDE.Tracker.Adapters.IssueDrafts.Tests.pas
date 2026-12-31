unit Atlas.IDE.Tracker.Adapters.IssueDrafts.Tests;

// Tests des Vertrags IAtlasIssueDrafts (#2643) auf der Seite des Trackers mit einer Fälschung von „Issue anlegen“: Der
// Entwurf geht unverändert weiter, abgeschaltet bewirkt der Aufruf nichts. Die Seite des Debuggers prüft
// Atlas.IDE.Debugger.Debug.Internals.RuntimeIssue.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueDraftsAdapterTests = class
  public
    [Test]
    procedure DraftReachesNewIssue;
    [Test]
    procedure DisabledDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Adapters.IssueDrafts;

type
  /// <summary>„Issue anlegen“ ohne IDE: merkt sich die Aufrufe.</summary>
  TFakeNewIssueEntry = class(TInterfacedObject, IAtlasNewIssueEntry)
  private
    FBugs: Boolean;
    FOpened: TArray<string>;
  public
    /// <summary>issues.create an.</summary>
    function Enabled: Boolean;
    /// <summary>Nicht benutzt.</summary>
    procedure FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
    /// <summary>Nicht benutzt.</summary>
    procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>);
    /// <summary>Wert von Bugs.</summary>
    function BugsEnabled: Boolean;
    /// <summary>Merkt die Exception-Klasse von ASource.</summary>
    procedure FromBug(const ASource: TAtlasIssueDraftSource);
    /// <summary>issues.create.fromCrash.</summary>
    property Bugs: Boolean read FBugs write FBugs;
    /// <summary>Exception-Klassen der geöffneten Entwürfe.</summary>
    property Opened: TArray<string> read FOpened;
  end;

{ TFakeNewIssueEntry }

function TFakeNewIssueEntry.Enabled: Boolean;
begin
  Result := True;
end;

procedure TFakeNewIssueEntry.FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
begin
  Assert.Fail('nicht erwartet');
end;

procedure TFakeNewIssueEntry.FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>);
begin
  Assert.Fail('nicht erwartet');
end;

function TFakeNewIssueEntry.BugsEnabled: Boolean;
begin
  Result := FBugs;
end;

procedure TFakeNewIssueEntry.FromBug(const ASource: TAtlasIssueDraftSource);
begin
  FOpened := FOpened + [ASource.ExceptionClass];
end;

{ TAtlasIssueDraftsAdapterTests }

procedure TAtlasIssueDraftsAdapterTests.DraftReachesNewIssue;
var
  mEntry: TFakeNewIssueEntry;
  mEntryRef: IAtlasNewIssueEntry;
  mDrafts: IAtlasIssueDrafts;
  mSource: TAtlasIssueDraftSource;
begin
  mEntry := TFakeNewIssueEntry.Create;
  mEntryRef := mEntry;
  mEntry.Bugs := True;
  mDrafts := TAtlasIssueDraftsAdapter.Create(mEntryRef);
  Assert.IsTrue(mDrafts.Enabled);
  mSource := Default(TAtlasIssueDraftSource);
  mSource.ExceptionClass := 'EConvertError';
  mDrafts.OpenBugDraft(mSource);
  Assert.AreEqual('EConvertError', string.Join(',', mEntry.Opened));
end;

procedure TAtlasIssueDraftsAdapterTests.DisabledDoesNothing;
var
  mEntry: TFakeNewIssueEntry;
  mEntryRef: IAtlasNewIssueEntry;
  mDrafts: IAtlasIssueDrafts;
begin
  mEntry := TFakeNewIssueEntry.Create;
  mEntryRef := mEntry;
  mDrafts := TAtlasIssueDraftsAdapter.Create(mEntryRef);
  Assert.IsFalse(mDrafts.Enabled, 'issues.create.fromCrash aus');
  mDrafts.OpenBugDraft(Default(TAtlasIssueDraftSource));
  Assert.AreEqual(0, Integer(Length(mEntry.Opened)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueDraftsAdapterTests);

end.
