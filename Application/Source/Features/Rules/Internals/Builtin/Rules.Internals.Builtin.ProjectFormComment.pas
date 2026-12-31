/// <summary>Regel project-form-comment: Formular-Kommentar eines Projekteintrags fehlt oder stimmt nicht.</summary>
/// <remarks>
/// Formular-Kommentar der Projekteinträge (project-form-comment, #3480): Hinter "X in 'X.pas'" steht in .dpr und
/// .dpk der Name des Formulars ({frmX}), bei Rahmen und Datenmodulen mit Klasse ({fraX: TFrame},
/// {dmX: TDataModule}). Der Compiler übergeht ihn, die IDE liest daraus, dass die Unit ein Formular hat
/// (Projektverwaltung, Designer, Liste „Automatisch erzeugen“). Fälle (Option cases, Vorgabe alle):
///   missing      Die Unit bindet eine Formulardatei ein ({$R *.dfm}, {$R *.fmx}), der Eintrag hat keinen Kommentar.
///   name         Der Name im Kommentar weicht vom Wurzelobjekt der Formulardatei ab (ohne Groß-/Kleinschreibung).
///   kind         Rahmen ohne ": TFrame", Datenmodul ohne Klasse, Formular mit Klasse. Die Art kommt aus der
///                Vorfahrenkette (Unit, dann Index); ist sie unbekannt, schweigt der Fall.
///   superfluous  Kommentar an einer Unit ohne Formulardatei (weder {$R} noch .dfm/.fmx daneben).
/// Ohne lesbare Unit oder Formulardatei schweigt die Regel für den Eintrag; eine eingebundene, aber fehlende
/// Formulardatei meldet form-resource-missing. Korrekturen ändern den Kommentar und gleichen &lt;Form> bzw.
/// &lt;DesignClass> der .dproj mit an, damit project-files-out-of-sync danach still bleibt.
/// </remarks>
unit Rules.Internals.Builtin.ProjectFormComment;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cProjectFormCommentRuleId = 'project-form-comment';

type
  TProjectFormCommentRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet project-form-comment in ARegistry an.</summary>
procedure RegisterProjectFormCommentRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.ProjectFileEdits,
  Rules.Internals.Builtin.Forms,
  Rules.Internals.Builtin.ProjectFiles,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TFormCommentText = (Title, Missing, NameDiffers, FrameKind, ModuleKind, FormKind, Superfluous, AddFix, RenameFix,
    KindFix, RemoveFix, AlsoProject);

  /// <summary>Art der Wurzelklasse einer Formulardatei.</summary>
  TFormKind = (Unknown, Form, Frame, Module);

const
  cTexts: array[TFormCommentText] of TAtlasText = (
    (De: 'Formular-Kommentar in der Projektquelle passt nicht zur Formulardatei.';
     En: 'Form comment in project source does not match the form file.'),
    (De: '%s hat eine Formulardatei (%s, %s), aber keinen Formular-Kommentar; die IDE behandelt die Unit wie reinen ' +
     'Code.';
     En: '%s has a form file (%s, %s) but no form comment; the IDE treats it as a plain code unit.'),
    (De: 'Formular-Kommentar {%s} passt nicht zu %s (%s).'; En: 'Form comment {%s} does not match %s (%s).'),
    (De: '%s ist ein Rahmen: Der Formular-Kommentar braucht ": TFrame".';
     En: '%s is a frame: the form comment needs ": TFrame".'),
    (De: '%s ist ein Datenmodul: Der Formular-Kommentar braucht die Klasse (": %s").';
     En: '%s is a data module: the form comment needs its class (": %s").'),
    (De: '%s ist ein Formular: Der Formular-Kommentar hat keine Klasse.';
     En: '%s is a form: the form comment takes no class.'),
    (De: 'Formular-Kommentar {%s}, aber %s hat keine Formulardatei.';
     En: 'Form comment {%s}, but %s has no form file.'),
    (De: 'Formular-Kommentar %s ergänzen'; En: 'Add form comment %s'),
    (De: 'Formular-Kommentar in %s umbenennen'; En: 'Rename form comment to %s'),
    (De: 'Formular-Kommentar in %s ändern'; En: 'Change form comment to %s'),
    (De: 'Formular-Kommentar entfernen'; En: 'Remove form comment'),
    (De: '%s (auch in %s)'; En: '%s (also in %s)'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Vorfahrenkette höchstens so tief verfolgen.</summary>
  cMaxDepth = 32;

type
  /// <summary>Was zur Unit eines Eintrags gehört: eingebundene Formulardatei und ihr Wurzelobjekt.</summary>
  TEntryForm = record
    /// <summary>Die Unit bindet eine Formulardatei ein oder eine liegt daneben.</summary>
    HasForm: Boolean;
    /// <summary>Pfad der Formulardatei relativ zur Projektquelle; '' ohne lesbare Datei.</summary>
    FormFile: string;
    RootName: string;
    Kind: TFormKind;
    /// <summary>Klasse für den Kommentar eines Datenmoduls (TDataModule, TWebModule …); sonst ''.</summary>
    ModuleClass: string;
  end;

  /// <summary>Ein Lauf über die Projekteinträge einer .dpr bzw. .dpk.</summary>
  TFormCommentCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCases: TArray<string>;
    FHasProject: Boolean;
    FProject: TProjectInfo;
    FProjectText: string;
    FProjectFile: string;
    function Enabled(const ACase: string): Boolean;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function KindOf(const ADirectAncestor: string; out AModuleClass: string): TFormKind;
    function FormOf(const AEntry: TPackageEntry; out AForm: TEntryForm): Boolean;
    function CommentText(const AName, AClass: string): string;
    function Fix(const ATitle: string; const AEntry: TPackageEntry; const AEdit: TTextEdit;
      const AForm, AClass: string): TRuleFix;
    procedure CheckEntry(const AEntry: TPackageEntry);
    procedure CheckComment(const AEntry: TPackageEntry; const AForm: TEntryForm);
    procedure CheckKind(const AEntry: TPackageEntry; const AForm: TEntryForm);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; const ACases: TArray<string>);
    procedure Run(const AEntries: TArray<TPackageEntry>);
  end;

/// <summary>Alle Fälle der Option cases (Vorgabe).</summary>
function AllCases: TArray<string>;
begin
  Result := TArray<string>.Create('missing', 'name', 'kind', 'superfluous');
end;

function IsModuleBase(const AName: string): Boolean;
begin
  Result := SameText(AName, 'TDataModule') or SameText(AName, 'TWebModule') or SameText(AName, 'TService') or
    SameText(AName, 'TAndroidService') or SameText(AName, 'TCustomWebDispatcher');
end;

function IsFormBase(const AName: string): Boolean;
begin
  Result := SameText(AName, 'TForm') or SameText(AName, 'TCustomForm');
end;

{ TFormCommentCheck }

constructor TFormCommentCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  const ACases: TArray<string>);
var
  mSource: TPackageSource;
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FCases := ACases;
  FHasProject := ReadProjectFiles(AContext, mSource, FProjectText, FProjectFile, FProject);
end;

function TFormCommentCheck.Enabled(const ACase: string): Boolean;
begin
  Result := IndexText(ACase, FCases) >= 0;
end;

function TFormCommentCheck.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
  mFormat: TFileFormat;
begin
  AText := '';
  Result := Assigned(FContext.ReadFile) and FContext.ReadFile(AFileName, mBytes);
  if Result then
  begin
    AText := TFileEncoding.Decode(mBytes, mFormat);
  end;
end;

/// <summary>Art aus der Vorfahrenkette ab dem direkten Vorfahren (aus der Unit), weiter über den Index.</summary>
function TFormCommentCheck.KindOf(const ADirectAncestor: string; out AModuleClass: string): TFormKind;
var
  mName, mNext: string;
  mDepth: Integer;
  mLocation: TSymbolLocation;
begin
  AModuleClass := '';
  mName := ADirectAncestor;
  for mDepth := 1 to cMaxDepth do
  begin
    if mName = '' then
    begin
      Break;
    end;
    if SameText(mName, 'TFrame') then
    begin
      Exit(TFormKind.Frame);
    end;
    if IsModuleBase(mName) then
    begin
      AModuleClass := mName;
      if SameText(mName, 'TCustomWebDispatcher') then
      begin
        AModuleClass := 'TWebModule';
      end;
      Exit(TFormKind.Module);
    end;
    if IsFormBase(mName) then
    begin
      Exit(TFormKind.Form);
    end;
    if FContext.Index = nil then
    begin
      Break;
    end;
    mNext := '';
    for mLocation in FContext.Index.FindSymbols(mName) do
    begin
      if (mLocation.Symbol.Kind = TIndexSymbolKind.ClassType) and (Length(mLocation.Symbol.Ancestors) > 0) then
      begin
        mNext := mLocation.Symbol.Ancestors[0];
        Break;
      end;
    end;
    mName := mNext;
  end;
  Result := TFormKind.Unknown;
end;

/// <summary>Formulardatei der Unit des Eintrags; False, wenn die Unit nicht lesbar ist (dann schweigt die Regel).
/// </summary>
function TFormCommentCheck.FormOf(const AEntry: TPackageEntry; out AForm: TEntryForm): Boolean;
var
  mUnitText, mFormText, mBase, mFileName, mExtension: string;
  mToken: TPascalToken;
  mModel: TFormModel;
  mData: TBytes;
begin
  AForm := Default(TEntryForm);
  Result := ReadText(AEntry.Path, mUnitText);
  if not Result then
  begin
    Exit;
  end;
  mBase := ChangeFileExt(AEntry.Path, '');
  for mToken in TPascalLexer.Tokenize(mUnitText) do
  begin
    if (mToken.Kind = TPascalTokenKind.Directive) and
      TFormResourceMissingRule.FormResource(mToken.Text, mBase, mFileName) then
    begin
      AForm.HasForm := True;
      // {$R Name.dfm} gilt relativ zum Ordner der Unit.
      if not StartsText(mBase, mFileName) then
      begin
        mFileName := TProjectPaths.Combine(TProjectPaths.DirectoryOf(AEntry.Path), mFileName);
      end;
      AForm.FormFile := mFileName;
      Break;
    end;
  end;
  if not AForm.HasForm then
  begin
    for mExtension in TArray<string>.Create('.dfm', '.fmx') do
    begin
      if Assigned(FContext.ReadFile) and FContext.ReadFile(mBase + mExtension, mData) then
      begin
        AForm.HasForm := True;
        AForm.FormFile := mBase + mExtension;
        Break;
      end;
    end;
  end;
  if not AForm.HasForm or not ReadText(AForm.FormFile, mFormText) then
  begin
    AForm.FormFile := '';
    Exit;
  end;
  mModel := TFormModel.Create(mFormText, mUnitText);
  try
    if (mModel.Document <> nil) and (mModel.Document.Root <> nil) then
    begin
      AForm.RootName := mModel.Document.Root.Name;
    end;
    AForm.Kind := KindOf(mModel.Ancestor, AForm.ModuleClass);
  finally
    mModel.Free;
  end;
end;

function TFormCommentCheck.CommentText(const AName, AClass: string): string;
begin
  Result := '{' + AName + '}';
  if AClass <> '' then
  begin
    Result := '{' + AName + ': ' + AClass + '}';
  end;
end;

/// <summary>Korrektur mit AEdit in der Projektquelle und, wenn die .dproj die Unit kennt, dem DCCReference mit
/// AForm und AClass.</summary>
function TFormCommentCheck.Fix(const ATitle: string; const AEntry: TPackageEntry; const AEdit: TTextEdit;
  const AForm, AClass: string): TRuleFix;
var
  mUnit: TProjectUnit;
  mProjectEdit: TTextEdit;
  mFile: TRuleFileEdits;
  mEntryFile: string;
begin
  Result := TRuleFix.Create(ATitle, [AEdit]);
  // Nur Kommentar und Formular-Angaben der .dproj: Der übersetzte Code bleibt gleich.
  Result.Safe := True;
  if not FHasProject then
  begin
    Exit;
  end;
  mEntryFile := TProjectPaths.Normalize(TProjectPaths.Combine(TProjectPaths.DirectoryOf(FContext.FileName),
    AEntry.Path));
  for mUnit in FProject.Units do
  begin
    if TPathKeys.Same(TProjectPaths.Normalize(mUnit.FileName), mEntryFile) and
      TProjectFileEdits.ReplaceReferenceEdit(FProjectText, mUnit.Line, AEntry.Path, AForm, AClass, mProjectEdit) then
    begin
      mFile := Default(TRuleFileEdits);
      mFile.FileName := FProjectFile;
      mFile.Edits := [mProjectEdit];
      mFile.BaseText := FProjectText;
      Result.Title := cTexts[TFormCommentText.AlsoProject].Fmt([ATitle, ExtractFileName(FProjectFile)]);
      Result.OtherFiles := [mFile];
      Exit;
    end;
  end;
end;

procedure TFormCommentCheck.CheckComment(const AEntry: TPackageEntry; const AForm: TEntryForm);
var
  mClass, mComment: string;
  mFix: TRuleFix;
begin
  mClass := '';
  if AForm.Kind = TFormKind.Frame then
  begin
    mClass := 'TFrame';
  end
  else if AForm.Kind = TFormKind.Module then
  begin
    mClass := AForm.ModuleClass;
  end;
  if AEntry.Form = '' then
  begin
    if Enabled('missing') then
    begin
      mComment := CommentText(AForm.RootName, mClass);
      mFix := Fix(cTexts[TFormCommentText.AddFix].Fmt([mComment]), AEntry,
        TTextEdit.Create(TTextRange.Create(AEntry.PathRange.EndPos, AEntry.PathRange.EndPos), ' ' + mComment),
        AForm.RootName, mClass);
      // Unbekannte Art (Vorfahr nicht im Index): Die Korrektur rät "Formular", also nicht für --fix.
      mFix.Safe := AForm.Kind <> TFormKind.Unknown;
      FReport.Add(TTextRange.Create(AEntry.Range.StartPos, AEntry.PathRange.EndPos),
        cTexts[TFormCommentText.Missing].Fmt([AEntry.Name, AForm.FormFile, AForm.RootName]), [mFix]);
    end;
    Exit;
  end;
  if Enabled('name') and not SameText(AEntry.Form, AForm.RootName) then
  begin
    mComment := CommentText(AForm.RootName, AEntry.FormClass);
    mFix := Fix(cTexts[TFormCommentText.RenameFix].Fmt([mComment]), AEntry,
      TTextEdit.Create(AEntry.FormRange, mComment), AForm.RootName, AEntry.FormClass);
    FReport.Add(AEntry.FormRange, cTexts[TFormCommentText.NameDiffers].Fmt([AEntry.Form, AForm.FormFile,
      AForm.RootName]), [mFix]);
    Exit;
  end;
  CheckKind(AEntry, AForm);
end;

procedure TFormCommentCheck.CheckKind(const AEntry: TPackageEntry; const AForm: TEntryForm);
var
  mMessage, mClass, mComment: string;
begin
  if not Enabled('kind') then
  begin
    Exit;
  end;
  mMessage := '';
  mClass := '';
  case AForm.Kind of
    TFormKind.Frame:
      if not SameText(AEntry.FormClass, 'TFrame') then
      begin
        mClass := 'TFrame';
        mMessage := cTexts[TFormCommentText.FrameKind].Fmt([AEntry.Form]);
      end;
    TFormKind.Module:
      if (AEntry.FormClass = '') or SameText(AEntry.FormClass, 'TFrame') then
      begin
        mClass := AForm.ModuleClass;
        mMessage := cTexts[TFormCommentText.ModuleKind].Fmt([AEntry.Form, AForm.ModuleClass]);
      end;
    TFormKind.Form:
      if AEntry.FormClass <> '' then
      begin
        mMessage := cTexts[TFormCommentText.FormKind].Fmt([AEntry.Form]);
      end;
    TFormKind.Unknown:
      // Vorfahr nicht aufgelöst (Unit außerhalb des Index): Über die Art lässt sich nichts sagen.
      Exit;
  end;
  if mMessage = '' then
  begin
    Exit;
  end;
  mComment := CommentText(AEntry.Form, mClass);
  FReport.Add(AEntry.FormRange, mMessage, [Fix(cTexts[TFormCommentText.KindFix].Fmt([mComment]), AEntry,
    TTextEdit.Create(AEntry.FormRange, mComment), AEntry.Form, mClass)]);
end;

procedure TFormCommentCheck.CheckEntry(const AEntry: TPackageEntry);
var
  mForm: TEntryForm;
begin
  if (AEntry.Path = '') or TTextRange.AnyContains(FContext.InactiveRanges, AEntry.Range.StartPos) or
    not FormOf(AEntry, mForm) then
  begin
    Exit;
  end;
  if not mForm.HasForm then
  begin
    if (AEntry.Form <> '') and Enabled('superfluous') then
    begin
      FReport.Add(AEntry.FormRange, cTexts[TFormCommentText.Superfluous].Fmt([AEntry.Form,
        ExtractFileName(AEntry.Path)]), [Fix(cTexts[TFormCommentText.RemoveFix].Text, AEntry,
        TTextEdit.Create(TTextRange.Create(AEntry.PathRange.EndPos, AEntry.FormRange.EndPos), ''), '', '')]);
    end;
    Exit;
  end;
  if (mForm.FormFile <> '') and (mForm.RootName <> '') then
  begin
    CheckComment(AEntry, mForm);
  end;
end;

procedure TFormCommentCheck.Run(const AEntries: TArray<TPackageEntry>);
var
  mEntry: TPackageEntry;
begin
  for mEntry in AEntries do
  begin
    CheckEntry(mEntry);
  end;
end;

{ TProjectFormCommentRule }

function TProjectFormCommentRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectFormCommentRuleId, TRuleSeverity.Warning,
    cTexts[TFormCommentText.Title].Text);
end;

procedure TProjectFormCommentRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mCheck: TFormCommentCheck;
begin
  if not Assigned(AContext.ReadFile) or (AContext.FileName = '') then
  begin
    Exit;
  end;
  mSource := TPackageReader.Read(AContext.Text);
  if not (mSource.IsProgram or mSource.IsPackage) then
  begin
    Exit;
  end;
  mCheck := TFormCommentCheck.Create(AContext, AReport, TRuleOptions.Strings(AContext.Options, 'cases', AllCases));
  try
    mCheck.Run(mSource.ProjectEntries);
  finally
    mCheck.Free;
  end;
end;

procedure RegisterProjectFormCommentRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectFormCommentRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.ProjectFormComment', cTexts);

end.
