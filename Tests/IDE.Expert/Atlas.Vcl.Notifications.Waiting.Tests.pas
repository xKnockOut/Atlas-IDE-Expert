unit Atlas.Vcl.Notifications.Waiting.Tests;

// Hinweis, der auf die IDE wartet (#513, #2585): eingeblendet erst mit der IDE vorn, einmal, Antwort mit Nummer,
// Wegnehmen auch vor dem Einblenden.

interface

uses
  DUnitX.TestFramework,
  Atlas.Vcl.Notifications.Waiting;

type
  /// <summary>TAtlasWaitingNotice.</summary>
  [TestFixture]
  TAtlasWaitingNoticeTests = class
  private
    FNotice: TAtlasWaitingNotice;
    FActive: Boolean;
    FAnswer: Integer;
    /// <summary>Zeigt AText mit zwei Antworten.</summary>
    procedure Show(const AText: string);
    /// <summary>Steht ein Hinweis auf dem Bildschirm?</summary>
    function Shown: Boolean;
  public
    /// <summary>Hinweis mit Attrappen; die IDE liegt vorn.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Gibt den Hinweis frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Mit der IDE vorn steht der Hinweis gleich da; die Antwort kommt mit ihrer Nummer.</summary>
    [Test]
    procedure ShowsAndAnswers;
    /// <summary>Liegt ein anderes Programm vorn, wartet der Hinweis und kommt dann genau einmal; der letzte gilt.
    /// </summary>
    [Test]
    procedure WaitsForTheIde;
    /// <summary>Wegnehmen antwortet nicht und nimmt auch einen wartenden Hinweis weg.</summary>
    [Test]
    procedure DismissTakesAway;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Style.Palette;

const
  cNoAnswer = -1;

{ TAtlasWaitingNoticeTests }

procedure TAtlasWaitingNoticeTests.SetUp;
begin
  FActive := True;
  FAnswer := cNoAnswer;
  FNotice := TAtlasWaitingNotice.Create(
    function: TAtlasColors
    begin
      Result := TAtlasColors.Light;
    end,
    function: Boolean
    begin
      Result := FActive;
    end,
    procedure(AIndex: Integer)
    begin
      FAnswer := AIndex;
    end);
end;

procedure TAtlasWaitingNoticeTests.TearDown;
begin
  FreeAndNil(FNotice);
end;

procedure TAtlasWaitingNoticeTests.Show(const AText: string);
begin
  FNotice.Show('Titel', AText, TArray<string>.Create('Ja', 'Nein'));
end;

function TAtlasWaitingNoticeTests.Shown: Boolean;
begin
  Result := (FNotice.Toast <> nil) and FNotice.Toast.IsShown;
end;

procedure TAtlasWaitingNoticeTests.ShowsAndAnswers;
begin
  Assert.IsFalse(Shown, 'noch keiner gezeigt');
  Show('Text');
  Assert.IsTrue(Shown);
  Assert.AreEqual('Titel', FNotice.Toast.Title);
  Assert.AreEqual('Text', FNotice.Toast.Text);
  Assert.AreEqual(2, Integer(Length(FNotice.Toast.Actions)));
  Assert.AreEqual('Nein', FNotice.Toast.Actions[1]);
  FNotice.Toast.ClickAction(1);
  Assert.AreEqual(1, FAnswer);
  Assert.IsFalse(Shown, 'nach der Antwort weg');
end;

procedure TAtlasWaitingNoticeTests.WaitsForTheIde;
begin
  FActive := False;
  Show('Erster');
  Show('Zweiter');
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'die IDE liegt hinten');
  FActive := True;
  FNotice.ShowWaiting;
  Assert.IsTrue(Shown);
  Assert.AreEqual('Zweiter', FNotice.Toast.Text);
  FNotice.Toast.ClickAction(0);
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'nur einmal');
end;

procedure TAtlasWaitingNoticeTests.DismissTakesAway;
begin
  FNotice.Dismiss;
  Show('Text');
  FNotice.Dismiss;
  Assert.IsFalse(Shown);
  FActive := False;
  Show('Text');
  FNotice.Dismiss;
  FActive := True;
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'auch ein wartender');
  Assert.AreEqual(cNoAnswer, FAnswer, 'keine Antwort');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWaitingNoticeTests);

end.
