/// <summary>Tests zum Verschieben über die Befehle des Anbieters: Prüfung, Ergebnisse, Fortschritt, Abbruch.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.VersionMover.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

type
  /// <summary>Anbieter von Befehlen mit festen Antworten.</summary>
  TFakeVersionCommands = class(TInterfacedObject, IAtlasTrackerBulkCommands)
  public
    /// <summary>Fehler der Prüfung; None = sie antwortet.</summary>
    CheckError: TAtlasCiFetchError;
    /// <summary>Grund, warum der Befehl nicht gilt; '' = er gilt.</summary>
    Problem: string;
    /// <summary>Ergebnisse der Schreibzugriffe der Reihe nach, danach Ok.</summary>
    Answers: TArray<TAtlasTrackerWriteResult>;
    /// <summary>Aufrufe: „? Befehl (Zahl der Issues)“ beim Prüfen, „Kennung: Befehl“ beim Schreiben.</summary>
    Calls: TArray<string>;
    /// <inheritdoc/>
    function CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string;
      ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function RunCommand(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
  end;

  /// <summary>Tests von TAtlasTrackerVersionMoves.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionMovesTests = class
  private
    FFake: TFakeVersionCommands;
    FCommands: IAtlasTrackerBulkCommands;
    FLanguage: TAtlasLanguage;
    /// <summary>Gemeldeter Fortschritt.</summary>
    FProgress: string;
    /// <summary>So viele Issues sind bis zum Abbruch erlaubt; -1 = kein Abbruch.</summary>
    FCancelAfter: Integer;
    /// <summary>Verschiebt ATL-1 bis ATL-3; je Zeile Kennung, Ergebnis und Grund.</summary>
    function Moved: string;
  public
    /// <summary>Texte auf Deutsch, Anbieter ohne Fehler.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Anbieter ohne Befehle kann nicht verschieben; YouTrack und GitHub können es.</summary>
    [Test]
    procedure OnlyWithCommands;
    /// <summary>Zuerst prüfen, dann jedes Issue mit demselben Befehl; Fortschritt nach jedem.</summary>
    [Test]
    procedure ChecksThenRuns;
    /// <summary>Gilt der Befehl nicht, ist jedes Issue mit dem Grund abgelehnt, und nichts wird gesendet.</summary>
    [Test]
    procedure RefusedCommandChangesNothing;
    /// <summary>Antwortet der Tracker auf die Prüfung nicht: Grund beim ersten, der Rest nicht begonnen.</summary>
    [Test]
    procedure UnansweredCheckStartsNothing;
    /// <summary>Eine Ablehnung nennt den Text des Trackers, ein fehlendes Recht auch den Grund von Atlas.</summary>
    [Test]
    procedure RejectionNamesTheReason;
    /// <summary>Übernimmt der Tracker nichts, obwohl er angenommen hat, steht nur dieser Grund da.</summary>
    [Test]
    procedure IgnoredChangeNamesTheReason;
    /// <summary>Ohne Antwort ist das Issue unklar, und der Rest ist nicht begonnen.</summary>
    [Test]
    procedure NoAnswerIsUnclear;
    /// <summary>Nach dem Abbruch beginnt kein weiteres Issue.</summary>
    [Test]
    procedure CancelLeavesTheRest;
    /// <summary>Ohne Issues und ohne Fortschritt geschieht nichts Schlimmes.</summary>
    [Test]
    procedure WithoutProgressAndIssues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.VersionMover,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

const
  /// <summary>Befehl der Tests.</summary>
  cCommand = 'add Fix versions v2 remove Fix versions v1';
  /// <summary>Zeit je Issue.</summary>
  cTimeoutMs = 1000;

{ TFakeVersionCommands }

function TFakeVersionCommands.CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>;
  const ACommand: string; ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
begin
  Calls := Calls + ['? ' + ACommand + ' (' + IntToStr(Length(AKeys)) + ')'];
  ACheck := TAtlasCommandCheck.None(ACommand, ACaret);
  ACheck.Valid := Problem = '';
  ACheck.Problem := Problem;
  AError := CheckError;
  Result := CheckError = TAtlasCiFetchError.None;
end;

function TFakeVersionCommands.RunCommand(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
begin
  Calls := Calls + [AKey + ': ' + ACommand];
  Result := TAtlasBulkItem.Sent(AKey, TAtlasTrackerWriteResult.Ok);
  if Length(Calls) - 1 <= Length(Answers) then
  begin
    Result := TAtlasBulkItem.Sent(AKey, Answers[Length(Calls) - 2]);
  end;
end;

{ TAtlasTrackerVersionMovesTests }

procedure TAtlasTrackerVersionMovesTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeVersionCommands.Create;
  FCommands := FFake;
  FProgress := '';
  FCancelAfter := -1;
end;

procedure TAtlasTrackerVersionMovesTests.TearDown;
begin
  FFake := nil;
  FCommands := nil;
  FProgress := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasTrackerVersionMovesTests.Moved: string;
const
  cNames: array[TAtlasTrackerVersionMoveOutcome] of string = ('offen', 'geändert', 'abgelehnt', 'unklar');
var
  mMover: TAtlasTrackerVersionMover;
  mMove: TAtlasTrackerVersionMove;
  mItem: TAtlasTrackerVersionMoveItem;
begin
  mMove.Keys := TArray<string>.Create('ATL-1', 'ATL-2', 'ATL-3');
  mMove.Command := cCommand;
  mMover := TAtlasTrackerVersionMoves.Through(FCommands);
  Result := '';
  for mItem in mMover(TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs), mMove,
    function: Boolean
    begin
      Result := (FCancelAfter >= 0) and (Length(FFake.Calls) > FCancelAfter);
    end,
    procedure(ADone, ATotal: Integer)
    begin
      FProgress := FProgress + Format('%d/%d;', [ADone, ATotal]);
    end) do
  begin
    Result := Result + Trim(mItem.Key + ' ' + cNames[mItem.Outcome] + ' ' + mItem.Reason) + '|';
  end;
end;

procedure TAtlasTrackerVersionMovesTests.OnlyWithCommands;
var
  mProvider: IAtlasTrackerProvider;
  mMover: TAtlasTrackerVersionMover;
begin
  mMover := TAtlasTrackerVersionMoves.Through(nil);
  Assert.IsFalse(Assigned(mMover), 'kein Anbieter');
  mMover := TAtlasTrackerVersionMoves.Through(TInterfacedObject.Create as IInterface);
  Assert.IsFalse(Assigned(mMover), 'keine Befehle');
  mProvider := TAtlasYouTrackTracker.Create;
  mMover := TAtlasTrackerVersionMoves.Through(mProvider);
  Assert.IsTrue(Assigned(mMover), 'YouTrack');
  mProvider := TAtlasGitHubTracker.Create;
  mMover := TAtlasTrackerVersionMoves.Through(mProvider);
  Assert.IsTrue(Assigned(mMover), 'GitHub');
end;

procedure TAtlasTrackerVersionMovesTests.ChecksThenRuns;
begin
  Assert.AreEqual('ATL-1 geändert|ATL-2 geändert|ATL-3 geändert|', Moved);
  Assert.AreEqual('? ' + cCommand + ' (3)|ATL-1: ' + cCommand + '|ATL-2: ' + cCommand + '|ATL-3: ' + cCommand,
    string.Join('|', FFake.Calls));
  Assert.AreEqual('1/3;2/3;3/3;', FProgress);
end;

procedure TAtlasTrackerVersionMovesTests.RefusedCommandChangesNothing;
begin
  FFake.Problem := 'YouTrack kennt v2 nicht.';
  Assert.AreEqual('ATL-1 abgelehnt YouTrack kennt v2 nicht.|ATL-2 abgelehnt YouTrack kennt v2 nicht.|' +
    'ATL-3 abgelehnt YouTrack kennt v2 nicht.|', Moved);
  Assert.AreEqual(1, Integer(Length(FFake.Calls)), 'nur die Prüfung');
end;

procedure TAtlasTrackerVersionMovesTests.UnansweredCheckStartsNothing;
begin
  FFake.CheckError := TAtlasCiFetchError.Timeout;
  Assert.AreEqual('ATL-1 abgelehnt Der Tracker antwortet nicht (Zeitlimit).|ATL-2 offen|ATL-3 offen|', Moved);
  Assert.AreEqual(1, Integer(Length(FFake.Calls)), 'nur die Prüfung');
  // Nicht das Issue fehlt: Die Prüfung liest die Meilensteine bzw. gilt allen Issues.
  FFake.CheckError := TAtlasCiFetchError.NotFound;
  Assert.AreEqual('ATL-1 abgelehnt ' + TAtlasVersionMessages.ReadError(TAtlasCiFetchError.Unauthorized) +
    '|ATL-2 offen|ATL-3 offen|', Moved);
end;

procedure TAtlasTrackerVersionMovesTests.RejectionNamesTheReason;
begin
  FFake.Answers := TArray<TAtlasTrackerWriteResult>.Create(
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'Version fehlt'),
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
  Assert.AreEqual('ATL-1 abgelehnt Version fehlt|ATL-2 abgelehnt Keine Schreibrechte für ATL-2 (403).|' +
    'ATL-3 geändert|', Moved);
end;

procedure TAtlasTrackerVersionMovesTests.IgnoredChangeNamesTheReason;
begin
  FFake.Answers := TArray<TAtlasTrackerWriteResult>.Create(TAtlasTrackerWriteResult.Ok,
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 200, 'Nicht übernommen.'));
  Assert.IsTrue(Moved.StartsWith('ATL-1 geändert|ATL-2 abgelehnt Nicht übernommen.|'), 'das Token ist gültig');
end;

procedure TAtlasTrackerVersionMovesTests.NoAnswerIsUnclear;
begin
  FFake.Answers := TArray<TAtlasTrackerWriteResult>.Create(TAtlasTrackerWriteResult.Ok,
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, ''));
  Assert.AreEqual('ATL-1 geändert|ATL-2 unklar Tracker nicht erreichbar.|ATL-3 offen|', Moved);
end;

procedure TAtlasTrackerVersionMovesTests.CancelLeavesTheRest;
begin
  FCancelAfter := 1;
  Assert.AreEqual('ATL-1 geändert|ATL-2 offen|ATL-3 offen|', Moved);
end;

procedure TAtlasTrackerVersionMovesTests.WithoutProgressAndIssues;
var
  mMover: TAtlasTrackerVersionMover;
  mMove: TAtlasTrackerVersionMove;
begin
  mMover := TAtlasTrackerVersionMoves.Through(FCommands);
  mMove := Default(TAtlasTrackerVersionMove);
  mMove.Command := cCommand;
  Assert.AreEqual(0, Integer(Length(mMover(TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs), mMove, nil,
    nil))));
  FFake.CheckError := TAtlasCiFetchError.Network;
  Assert.AreEqual(0, Integer(Length(mMover(TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs), mMove, nil,
    nil))));
  mMove.Keys := TArray<string>.Create('ATL-1');
  FFake.CheckError := TAtlasCiFetchError.None;
  Assert.AreEqual(1, Integer(Length(mMover(TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs), mMove, nil,
    nil))));
end;

end.
