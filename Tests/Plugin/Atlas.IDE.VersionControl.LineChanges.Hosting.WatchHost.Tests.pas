/// <summary>Tests für den Beitrag des Hostings zum Stand der beobachteten Datei, ohne laufende IDE.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.WatchHost.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasLineWatchHost (BorlandIDEServices = nil).</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineWatchHostTests = class
  public
    /// <summary>Ohne Editor gibt es weder Datei noch Text, Neuzeichnen schadet nicht.</summary>
    [Test]
    procedure WithoutEditorNoText;
    /// <summary>Eine fehlende Basis kommt mit ihrem Namen in die Meldungsansicht.</summary>
    [Test]
    procedure MissingBaseIsNamed;
    /// <summary>Die Haken des Trackers gelten, sobald er sie setzt; Nachrichten nur, wenn er sie laden will.</summary>
    [Test]
    procedure TrackerHooksAreReadLate;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Hosting.WatchHost;

/// <summary>Sagt immer ja. Eigene Routine, damit der Rahmen des Tests sich nicht selbst hält.</summary>
function Always: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := True;
    end;
end;

/// <summary>Liefert zwei leere Nachrichten; eigene Routine wie Always.</summary>
function TwoMessages: TAtlasBlameMessagesHook;
begin
  Result :=
    function(const AVcs: IAtlasVersionControl; const AFileName: string;
      const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>
    begin
      Result := nil;
      SetLength(Result, 2);
    end;
end;

{ TAtlasLineWatchHostTests }

procedure TAtlasLineWatchHostTests.WithoutEditorNoText;
var
  mHooks: TAtlasLineWatchHooks;
  mFileName, mText: string;
begin
  mHooks := TAtlasLineWatchHost.Hooks(nil, nil);
  mFileName := 'A.pas';
  Assert.IsFalse(mHooks.TopText(mFileName, mText));
  Assert.AreEqual('', mFileName);
  mHooks.Repaint();
end;

procedure TAtlasLineWatchHostTests.MissingBaseIsNamed;
var
  mHooks: TAtlasLineWatchHooks;
  mShown: string;
begin
  mHooks := TAtlasLineWatchHost.Hooks(
    procedure(AText: string)
    begin
      mShown := AText;
    end, nil);
  mHooks.BaseMissing('develop');
  Assert.Contains(mShown, 'develop');
end;

procedure TAtlasLineWatchHostTests.TrackerHooksAreReadLate;
var
  mHooks: TAtlasLineWatchHooks;
  mBlame: TAtlasBlameHooks;
begin
  mBlame := Default(TAtlasBlameHooks);
  mHooks := TAtlasLineWatchHost.Hooks(nil,
    function: TAtlasBlameHooks
    begin
      Result := mBlame;
    end);
  Assert.IsFalse(mHooks.Wanted(), 'kein Tracker');
  Assert.AreEqual(0, Integer(Length(mHooks.Loader()(nil, 'A.pas', nil))));
  mBlame.Wanted := Always();
  Assert.IsFalse(mHooks.Wanted(), 'niemand lädt');
  mBlame.Messages := TwoMessages();
  Assert.IsTrue(mHooks.Wanted());
  Assert.AreEqual(2, Integer(Length(mHooks.Loader()(nil, 'A.pas', nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineWatchHostTests);

end.
