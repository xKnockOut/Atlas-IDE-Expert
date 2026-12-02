unit Atlas.IDE.Tests.Testing.Hosting.LeakSetupDialog.Tests;

// Dialog „Leckprüfung einrichten …“ (#1880) mit VCL: Der Konstruktor setzt die
// Vorauswahl, bevor die Varianten auf Klicks hören (sonst Zugriffsverletzung
// und kein Dialog); „Bericht als Datei“ nur mit FastMM, „Einrichten …“ nur mit
// einer möglichen Variante, ein Klick auf eine andere Variante passt beides an. Die Varianten liegen unter einem
// gemeinsamen Feld und bilden so für die VCL eine Gruppe.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasLeakSetupDialogTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PreselectsFastMM5WithFileReport;
    [Test]
    procedure SimpleWithoutFileReport;
    [Test]
    procedure PackageAllowsNoSetup;
    [Test]
    procedure ClickOnSimpleDisablesFileReport;
    [Test]
    procedure ChoicesFormOneGroup;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup,
  Atlas.IDE.Tests.Testing.Hosting.LeakSetupDialog,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

type
  /// <summary>Zugriff auf den geschützten Text eines Steuerelements.</summary>
  TControlAccess = class(TControl);

function Info: TAtlasLeakSetupInfo;
begin
  Result := Default(TAtlasLeakSetupInfo);
  Result.Project := 'C:\P\App.dproj';
  Result.MainSource := 'C:\P\App.dpr';
  Result.Platform := 'Win64';
  Result.HasUses := True;
  Result.HasMainBlock := True;
  Result.UsesManager := TAtlasLeakChoice.Simple;
  Result.DllName := 'FastMM_FullDebugMode64.dll';
end;

/// <summary>Steuerelement der Klasse AClass mit Text ACaption unter AParent; nil ohne.</summary>
function FindByCaption(AParent: TWinControl; AClass: TControlClass; const ACaption: string): TControl;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if (mControl is AClass) and (TControlAccess(mControl).Caption = ACaption) then
    begin
      Exit(mControl);
    end;
    if mControl is TWinControl then
    begin
      Result := FindByCaption(TWinControl(mControl), AClass, ACaption);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

function SetUpButton(ADialog: TAtlasLeakSetupDialog): TButton;
begin
  Result := FindByCaption(ADialog, TButton,
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakSetupButton)) as TButton;
end;

function FileReportBox(ADialog: TAtlasLeakSetupDialog): TCheckBox;
begin
  Result := FindByCaption(ADialog, TCheckBox,
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakFileReportOption)) as
    TCheckBox;
end;

function ChoiceButton(ADialog: TAtlasLeakSetupDialog; AText: TAtlasTestsHostingTextId): TRadioButton;
begin
  Result := FindByCaption(ADialog, TRadioButton, TAtlasTestsHostingTexts.Text(AText)) as TRadioButton;
end;

{ TAtlasLeakSetupDialogTests }

procedure TAtlasLeakSetupDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasLeakSetupDialogTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasLeakSetupDialogTests.PreselectsFastMM5WithFileReport;
var
  mInfo: TAtlasLeakSetupInfo;
  mDialog: TAtlasLeakSetupDialog;
begin
  mInfo := Info;
  mInfo.Sources[TAtlasLeakChoice.FastMM5].FileName := 'C:\Lib\FastMM5.pas';
  mDialog := TAtlasLeakSetupDialog.CreateFor(nil, mInfo);
  try
    mDialog.HandleNeeded;
    Assert.IsTrue(ChoiceButton(mDialog, TAtlasTestsHostingTextId.LeakChoiceFastMM5).Checked, 'Vorauswahl FastMM5');
    Assert.IsTrue(FileReportBox(mDialog).Enabled, 'Bericht als Datei mit FastMM');
    Assert.IsTrue(SetUpButton(mDialog).Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasLeakSetupDialogTests.SimpleWithoutFileReport;
var
  mDialog: TAtlasLeakSetupDialog;
begin
  mDialog := TAtlasLeakSetupDialog.CreateFor(nil, Info);
  try
    mDialog.HandleNeeded;
    Assert.IsTrue(ChoiceButton(mDialog, TAtlasTestsHostingTextId.LeakChoiceSimple).Checked, 'Vorauswahl Einfach');
    Assert.IsFalse(FileReportBox(mDialog).Enabled, 'Speichermanager der RTL meldet nur im Fenster');
    Assert.IsTrue(SetUpButton(mDialog).Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasLeakSetupDialogTests.PackageAllowsNoSetup;
var
  mInfo: TAtlasLeakSetupInfo;
  mDialog: TAtlasLeakSetupDialog;
begin
  mInfo := Info;
  mInfo.IsPackage := True;
  mDialog := TAtlasLeakSetupDialog.CreateFor(nil, mInfo);
  try
    mDialog.HandleNeeded;
    Assert.IsFalse(SetUpButton(mDialog).Enabled, 'keine Variante möglich');
    Assert.IsFalse(FileReportBox(mDialog).Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasLeakSetupDialogTests.ClickOnSimpleDisablesFileReport;
var
  mInfo: TAtlasLeakSetupInfo;
  mDialog: TAtlasLeakSetupDialog;
begin
  mInfo := Info;
  mInfo.Sources[TAtlasLeakChoice.FastMM4].FileName := 'C:\Lib\FastMM4.pas';
  mDialog := TAtlasLeakSetupDialog.CreateFor(nil, mInfo);
  try
    mDialog.HandleNeeded;
    Assert.IsTrue(FileReportBox(mDialog).Enabled, 'Vorauswahl FastMM4');
    ChoiceButton(mDialog, TAtlasTestsHostingTextId.LeakChoiceSimple).Checked := True;
    Assert.IsFalse(FileReportBox(mDialog).Enabled, 'nach Klick auf Einfach');
    Assert.IsTrue(SetUpButton(mDialog).Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasLeakSetupDialogTests.ChoicesFormOneGroup;
var
  mInfo: TAtlasLeakSetupInfo;
  mDialog: TAtlasLeakSetupDialog;
  mSimple, mFastMM4, mFastMM5: TRadioButton;
begin
  mInfo := Info;
  mInfo.Sources[TAtlasLeakChoice.FastMM4].FileName := 'C:\Lib\FastMM4.pas';
  mInfo.Sources[TAtlasLeakChoice.FastMM5].FileName := 'C:\Lib\FastMM5.pas';
  mDialog := TAtlasLeakSetupDialog.CreateFor(nil, mInfo);
  try
    mDialog.HandleNeeded;
    mSimple := ChoiceButton(mDialog, TAtlasTestsHostingTextId.LeakChoiceSimple);
    mFastMM4 := ChoiceButton(mDialog, TAtlasTestsHostingTextId.LeakChoiceFastMM4);
    mFastMM5 := ChoiceButton(mDialog, TAtlasTestsHostingTextId.LeakChoiceFastMM5);
    Assert.AreSame(mSimple.Parent, mFastMM4.Parent, 'ein Feld für alle Varianten');
    Assert.AreSame(mSimple.Parent, mFastMM5.Parent, 'ein Feld für alle Varianten');
    // Die Pfeiltasten wechseln unter den Geschwistern im selben Feld; andere Steuerelemente stehen dort nicht.
    Assert.AreEqual(3, mSimple.Parent.ControlCount, 'nur die Varianten im Feld');
    mFastMM4.Checked := True;
    Assert.IsFalse(mSimple.Checked, 'die VCL wählt die übrigen ab');
    Assert.IsFalse(mFastMM5.Checked, 'die VCL wählt die übrigen ab');
    Assert.IsTrue(mFastMM4.TabStop, 'Tabstopp am gewählten Knopf');
    Assert.IsFalse(mSimple.TabStop, 'kein Tabstopp an nicht gewählten Knöpfen');
    Assert.IsFalse(mFastMM5.TabStop, 'kein Tabstopp an nicht gewählten Knöpfen');
    Assert.IsTrue(FileReportBox(mDialog).Enabled, 'FastMM4 schreibt den Bericht als Datei');
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLeakSetupDialogTests);

end.
