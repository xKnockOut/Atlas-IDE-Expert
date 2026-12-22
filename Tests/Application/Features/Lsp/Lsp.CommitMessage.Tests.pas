/// <summary>Tests des Befehls atlas.server.commitMessage (#2587).</summary>
unit Lsp.CommitMessage.Tests;

interface

uses
  DUnitX.TestFramework,
  Lsp.CommitMessage;

type
  /// <summary>Argumente, Antwort mit und ohne Arbeitskopie, Vorschlag ohne zählende Änderung.</summary>
  [TestFixture]
  TLspCommitMessageTests = class
  private
    /// <summary>Datei und Titel, die bei der Quelle ankamen.</summary>
    FAsked: string;
    /// <summary>Text der Quelle; '' = keine Arbeitskopie.</summary>
    FText: string;
    /// <summary>Quelle der Tests: merkt die Anfrage in FAsked und antwortet mit FText.</summary>
    function Suggest(const AFileName, ATitle: string; out AText, AError: string): Boolean;
    /// <summary>Antwort des Befehls auf das Argument AArgument als JSON-Text.</summary>
    function Run(const AArgument: string): string;
  public
    /// <summary>Leert die Anfrage und den Text der Quelle.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Texte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Datei und Titel gehen an die Quelle, ihr Text kommt zurück.</summary>
    [Test]
    procedure PassesFileAndTitle;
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
  System.JSON;

{ TLspCommitMessageTests }

procedure TLspCommitMessageTests.Setup;
begin
  FAsked := '';
  FText := '';
end;

procedure TLspCommitMessageTests.TearDown;
begin
  FAsked := '';
  FText := '';
end;

function TLspCommitMessageTests.Suggest(const AFileName, ATitle: string; out AText, AError: string): Boolean;
begin
  FAsked := AFileName + '|' + ATitle;
  AText := FText;
  AError := 'keine Arbeitskopie';
  Result := FText <> '';
end;

function TLspCommitMessageTests.Run(const AArgument: string): string;
var
  mArguments, mAnswer: TJSONValue;
begin
  mAnswer := nil;
  mArguments := TJSONObject.ParseJSONValue(AArgument);
  try
    mAnswer := TLspCommitMessage.Execute(mArguments as TJSONArray, Suggest);
    Result := mAnswer.ToJSON([]);
  finally
    mAnswer.Free;
    mArguments.Free;
  end;
end;

procedure TLspCommitMessageTests.PassesFileAndTitle;
begin
  FText := 'Titel'#10#10'- Kasse: geändert';
  Assert.AreEqual('{"vcs":true,"text":"Titel\n\n- Kasse: geändert"}',
    Run('[{"uri": "Kasse.dproj", "title": "Titel"}]'));
  Assert.AreEqual('Kasse.dproj|Titel', FAsked);
end;

procedure TLspCommitMessageTests.TitleOnlyIsEmpty;
begin
  FText := 'Titel';
  Assert.AreEqual('{"vcs":true,"text":"Titel","empty":true}', Run('[{"uri": "Kasse.dproj", "title": "Titel"}]'));
end;

procedure TLspCommitMessageTests.WithoutWorkingCopyTheReasonAnswers;
begin
  Assert.AreEqual('{"vcs":false,"message":"keine Arbeitskopie"}', Run('[{"uri": "Kasse.dproj"}]'));
end;

procedure TLspCommitMessageTests.WithoutArgument;
begin
  Assert.AreEqual('{"vcs":false,"message":"keine Arbeitskopie"}', Run('[]'));
  Assert.AreEqual('|', FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCommitMessageTests);

end.
