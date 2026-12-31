/// <summary>Tests des Befehls atlas.server.commitMessage (#2587).</summary>
unit Lsp.Adapters.CommitMessage.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.CommitMessage.Progress,
  Lsp.Adapters.CommitMessage;

type
  /// <summary>Argumente, Antwort mit und ohne Arbeitskopie, Vorschlag ohne zählende Änderung.</summary>
  [TestFixture]
  TLspCommitMessageTests = class
  private
    /// <summary>Datei und Titel, die bei der Quelle ankamen.</summary>
    FAsked: string;
    /// <summary>Text der Quelle; '' = keine Arbeitskopie.</summary>
    FText: string;
    /// <summary>Dateien, die die Quelle zum Vorschlag nennt.</summary>
    FFiles: TArray<string>;
    /// <summary>Quelle der Tests: merkt die Anfrage in FAsked und antwortet mit FText.</summary>
    function Suggest(const ARequest: TLspCommitRequest; const AStep: TCommitStep;
      out ASuggestion: TLspCommitSuggestion): Boolean;
    /// <summary>Antwort des Befehls auf das Argument AArgument als JSON-Text.</summary>
    function Run(const AArgument: string): string;
  public
    /// <summary>Leert die Anfrage, den Text und die Dateien der Quelle.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Texte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Datei und Titel gehen an die Quelle, ihr Text kommt zurück.</summary>
    [Test]
    procedure PassesFileAndTitle;
    /// <summary>Die Antwort nennt die Dateien des Vorschlags; das Plugin prüft sie gegen assistants.exclude.</summary>
    [Test]
    procedure NamesTheFiles;
    /// <summary>Steht nur der Titel im Vorschlag, sagt die Antwort das.</summary>
    [Test]
    procedure TitleOnlyIsEmpty;
    /// <summary>Ohne Arbeitskopie kommt der Grund zurück.</summary>
    [Test]
    procedure WithoutWorkingCopyTheReasonAnswers;
    /// <summary>Ohne Argument fragt der Befehl mit leerer Datei und leerem Titel.</summary>
    [Test]
    procedure WithoutArgument;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

{ TLspCommitMessageTests }

procedure TLspCommitMessageTests.Setup;
begin
  FAsked := '';
  FText := '';
  FFiles := nil;
end;

procedure TLspCommitMessageTests.TearDown;
begin
  FAsked := '';
  FText := '';
  FFiles := nil;
end;

function TLspCommitMessageTests.Suggest(const ARequest: TLspCommitRequest; const AStep: TCommitStep;
  out ASuggestion: TLspCommitSuggestion): Boolean;
begin
  FAsked := ARequest.FileName + '|' + ARequest.Title;
  ASuggestion.Text := FText;
  ASuggestion.Files := FFiles;
  ASuggestion.Error := 'keine Arbeitskopie';
  Result := FText <> '';
end;

function TLspCommitMessageTests.Run(const AArgument: string): string;
var
  mArgument, mAnswer: TJSONObject;
begin
  mAnswer := nil;
  mArgument := TJsonRead.ParseObject(AArgument);
  try
    mAnswer := TLspCommitMessage.Answer(TLspCommitMessage.RequestOf(mArgument), Suggest, nil);
    Result := mAnswer.ToJSON([]);
  finally
    mAnswer.Free;
    mArgument.Free;
  end;
end;

procedure TLspCommitMessageTests.PassesFileAndTitle;
begin
  FText := 'Titel'#10#10'- Kasse: geändert';
  Assert.AreEqual('{"vcs":true,"text":"Titel\n\n- Kasse: geändert"}',
    Run('{"uri": "Kasse.dproj", "title": "Titel"}'));
  Assert.AreEqual('Kasse.dproj|Titel', FAsked);
end;

procedure TLspCommitMessageTests.NamesTheFiles;
begin
  FText := 'Titel'#10#10'- Kasse: geändert';
  FFiles := TArray<string>.Create('Kasse.pas', 'Alt/Kasse.pas');
  Assert.AreEqual('{"vcs":true,"text":"Titel\n\n- Kasse: geändert","files":["Kasse.pas","Alt/Kasse.pas"]}',
    Run('{"uri": "Kasse.dproj", "title": "Titel"}').Replace('\/', '/'));
end;

procedure TLspCommitMessageTests.TitleOnlyIsEmpty;
begin
  FText := 'Titel';
  Assert.AreEqual('{"vcs":true,"text":"Titel","empty":true}', Run('{"uri": "Kasse.dproj", "title": "Titel"}'));
end;

procedure TLspCommitMessageTests.WithoutWorkingCopyTheReasonAnswers;
begin
  Assert.AreEqual('{"vcs":false,"message":"keine Arbeitskopie"}', Run('{"uri": "Kasse.dproj"}'));
end;

procedure TLspCommitMessageTests.WithoutArgument;
begin
  Assert.AreEqual('{"vcs":false,"message":"keine Arbeitskopie"}', Run(''));
  Assert.AreEqual('|', FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCommitMessageTests);

end.
