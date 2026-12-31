unit Atlas.IDE.Editor.Refactoring.Internals.ClassExtraction.Tests;

// Eingabemaske „Mitglieder herauslösen“ (#664, #713) ohne VCL: Laden der
// Antwort von prepare, Häkchen (gesperrte bleiben), Prüfung von Name,
// Auswahl und Ziel-Unit sowie das JSON für den Server; für die Basisklasse
// abstrakte Methoden, Abhängigkeiten und das vorgewählte Ziel; für „Mitglied
// verschieben“ Ziele, Wahl und freiwillige Abhängigkeiten; für „Klasse
// herauslösen“ (#2151) Feld, Hinweise, Vorauswahl über Felder und „Aufrufer
// umschreiben“; Vorauswahl aus der Gliederung (#2578).

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtraction,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TClassExtractionModelTests = class
  private
    FModel: IAtlasClassExtractionModel;
    /// <summary>Dasselbe Modell als Klasse für das, was nur sie bietet; FModel hält es.</summary>
    FObject: TAtlasClassExtractionModel;
    function Prepared(const AJson: string): IAtlasClassExtractionModel;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadsCandidatesNotesAndUnits;
    [Test]
    procedure DisabledStaysUnchecked;
    [Test]
    procedure CheckAllSkipsDisabled;
    [Test]
    procedure RejectsBadAndReservedNames;
    [Test]
    procedure RejectsNameOfClass;
    [Test]
    procedure NeedsOneMember;
    [Test]
    procedure RejectsBadUnitName;
    [Test]
    procedure RequestJsonCarriesCheckedIds;
    [Test]
    procedure EmptyAnswerGivesEmptyModel;
    [Test]
    procedure OwnUnitMeansSameUnit;
    [Test]
    procedure LoadsSuperclassModesAndTarget;
    [Test]
    procedure AbstractOnlyWhereAllowed;
    [Test]
    procedure ReportsMissingDependency;
    [Test]
    procedure AbstractMethodNeedsNothing;
    [Test]
    procedure TakesDependenciesTransitively;
    [Test]
    procedure RequestJsonCarriesAbstractIds;
    [Test]
    procedure MoveUpPicksOneTarget;
    [Test]
    procedure MoveDownTakesSeveralTargets;
    [Test]
    procedure LoadsExtractClassFieldAndNotes;
    [Test]
    procedure CheckingFieldChecksItsUsers;
    [Test]
    procedure UncheckingFieldKeepsUsers;
    [Test]
    procedure SuperclassFieldChecksNothingElse;
    [Test]
    procedure RejectsBadFieldName;
    [Test]
    procedure RequestJsonCarriesFieldAndRewrite;
    [Test]
    procedure PreselectChecksExactlyNamed;
  end;

implementation

uses
  System.SysUtils;

const
  cBasis = '{"className":"TKunde","ownUnit":"Kunden","name":"IKunde","candidates":[' +
    '{"id":2,"name":"Speichern","kind":"method","display":"procedure Speichern;","visibility":"public",' +
    '"checked":true,"enabled":true,"reason":""},' +
    '{"id":3,"name":"Laden","kind":"method","display":"function Laden: Boolean;","visibility":"public",' +
    '"checked":true,"enabled":true,"reason":""},' +
    '{"id":5,"name":"Create","kind":"method","display":"constructor Create;","visibility":"public",' +
    '"checked":true,"enabled":false,"reason":"Konstruktor"},' +
    '{"id":7,"name":"Name","kind":"property","display":"property Name: string","visibility":"public",' +
    '"checked":false,"enabled":true,"reason":"bekommt GetName und SetName"}],' +
    '"notes":["TKunde erbt jetzt von TInterfacedObject"],"units":["Haupt","Kunden.Daten"]}';

  // Basisklasse (#713): Run benutzt Helper, Helper benutzt FItems; Show darf abstrakt werden, Done nicht.
  cSuper = '{"className":"TPdfExport","ownUnit":"Export","name":"TExportBase","unit":"ExportBase","candidates":[' +
    '{"id":1,"name":"FItems","kind":"field","display":"FItems: TStrings;","visibility":"private",' +
    '"enabled":true,"canAbstract":false,"abstract":false,"needs":[]},' +
    '{"id":2,"name":"Helper","kind":"method","display":"procedure Helper;","visibility":"private",' +
    '"enabled":true,"canAbstract":true,"abstract":false,"needs":[1]},' +
    '{"id":3,"name":"Run","kind":"method","display":"procedure Run;","visibility":"public",' +
    '"enabled":true,"canAbstract":true,"abstract":true,"needs":[2]},' +
    '{"id":4,"name":"Done","kind":"method","display":"class procedure Done;","visibility":"public",' +
    '"enabled":true,"canAbstract":false,"abstract":true,"reason":"Klassenmethode","needs":[]}],' +
    '"notes":[],"units":["ExportBase"]}';

  // Mitglied verschieben (#675): nach oben ein Ziel, nach unten mehrere.
  cMoveUp = '{"className":"TChild","ownUnit":"Kind","member":"Fill","direction":"up","name":"","candidates":[' +
    '{"id":0,"name":"FItems","kind":"field","display":"FItems: TStrings;","visibility":"private",' +
    '"checked":false,"enabled":true,"canAbstract":false,"needs":[]},' +
    '{"id":2,"name":"Fill","kind":"method","display":"procedure Fill;","visibility":"public",' +
    '"checked":true,"enabled":true,"canAbstract":true,"needs":[0]}],' +
    '"targets":[{"name":"TBase","unit":"Basis","checked":true},{"name":"TRoot","unit":"Root","checked":false}],' +
    '"multiTarget":false,"needsRequired":true,"option":{"kind":"overrideSiblings","value":true},"notes":[]}';
  cMoveDown = '{"className":"TBase","ownUnit":"Basis","member":"Show","direction":"down","name":"","candidates":[' +
    '{"id":0,"name":"FData","kind":"field","display":"FData: string;","visibility":"private",' +
    '"checked":false,"enabled":true,"needs":[]},' +
    '{"id":1,"name":"Show","kind":"method","display":"procedure Show;","visibility":"public",' +
    '"checked":true,"enabled":true,"needs":[0]}],' +
    '"targets":[{"name":"TChild","unit":"Kind","checked":true},{"name":"TOther","unit":"Kind","checked":true}],' +
    '"multiTarget":true,"needsRequired":false,"option":{"kind":"keepAbstract","value":false},"notes":[]}';

  // Klasse herauslösen (#2151): Aufruf auf FStrasse; FormatAdresse nutzt FStrasse und FOrt, Ort liest FOrt,
  // Anschrift nutzt FName und FormatAdresse.
  cExtract = '{"className":"TKunde","ownUnit":"Kunden","name":"TKundeStrasse","field":"FStrasse_",' +
    '"candidates":[' +
    '{"id":0,"name":"FName","kind":"field","display":"FName: string;","visibility":"private",' +
    '"checked":false,"enabled":true,"reason":"","note":"","needs":[]},' +
    '{"id":1,"name":"FStrasse","kind":"field","display":"FStrasse: string;","visibility":"private",' +
    '"checked":true,"enabled":true,"reason":"","note":"","needs":[]},' +
    '{"id":2,"name":"FOrt","kind":"field","display":"FOrt: string;","visibility":"private",' +
    '"checked":false,"enabled":true,"reason":"","note":"","needs":[]},' +
    '{"id":3,"name":"FormatAdresse","kind":"method","display":"function FormatAdresse: string;",' +
    '"visibility":"public","checked":false,"enabled":true,"reason":"","note":"nutzt auch FOrt","needs":[1,2]},' +
    '{"id":4,"name":"Ort","kind":"property","display":"property Ort: string","visibility":"public",' +
    '"checked":false,"enabled":true,"reason":"","note":"nutzt auch FOrt","needs":[2]},' +
    '{"id":5,"name":"Anschrift","kind":"method","display":"function Anschrift: string;","visibility":"public",' +
    '"checked":false,"enabled":true,"reason":"","note":"nutzt auch FName","needs":[0,3]},' +
    '{"id":6,"name":"Show","kind":"method","display":"procedure Show; virtual;","visibility":"public",' +
    '"checked":false,"enabled":false,"reason":"virtual","note":"","needs":[2]}],' +
    '"units":["Kunden.KundeStrasse"],"unit":""}';

{ TClassExtractionModelTests }

procedure TClassExtractionModelTests.PreselectChecksExactlyNamed;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cBasis);
  // Laden und Name gewählt, Create gesperrt: bleibt aus; Speichern war vom Server angehakt.
  FObject.Preselect(['laden', 'Name', 'Create']);
  Assert.IsFalse(mModel[0].Checked, 'Speichern');
  Assert.IsTrue(mModel[1].Checked, 'Laden');
  Assert.IsFalse(mModel[2].Checked, 'Create');
  Assert.IsTrue(mModel[3].Checked, 'Name');
  // Ohne Namen bleibt die Auswahl.
  FObject.Preselect(nil);
  Assert.AreEqual(2, FObject.CheckedCount);
end;

function TClassExtractionModelTests.Prepared(const AJson: string): IAtlasClassExtractionModel;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    FObject := TAtlasClassExtractionModel.Create(mValue as TJSONObject);
    FModel := FObject;
  finally
    mValue.Free;
  end;
  Result := FModel;
end;

procedure TClassExtractionModelTests.TearDown;
begin
  FObject := nil;
  FModel := nil;
end;

procedure TClassExtractionModelTests.LoadsCandidatesNotesAndUnits;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cBasis);
  Assert.AreEqual('TKunde', mModel.Source.SourceClass);
  Assert.AreEqual('Kunden', mModel.Source.OwnUnit);
  Assert.AreEqual('IKunde', mModel.Name);
  Assert.AreEqual(4, Integer(mModel.Count));
  Assert.AreEqual(3, mModel[1].Id);
  Assert.AreEqual('function Laden: Boolean;', mModel[1].Display);
  Assert.AreEqual('property', mModel[3].Kind);
  Assert.AreEqual('bekommt GetName und SetName', mModel[3].Reason);
  Assert.AreEqual(1, Integer(Length(mModel.Source.Notes)));
  Assert.AreEqual(2, Integer(Length(mModel.Source.Units)));
  Assert.AreEqual('Kunden.Daten', mModel.Source.Units[1]);
  Assert.AreEqual('', mModel.TargetUnit);
end;

procedure TClassExtractionModelTests.DisabledStaysUnchecked;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cBasis);
  // Gesperrt und vom Server angehakt: bleibt trotzdem aus.
  Assert.IsFalse(mModel[2].Checked);
  mModel.SetChecked(2, True);
  Assert.IsFalse(mModel[2].Checked);
  mModel.SetChecked(0, False);
  Assert.IsFalse(mModel[0].Checked);
  mModel.SetChecked(-1, True);
  mModel.SetChecked(99, True);
  Assert.AreEqual(1, FObject.CheckedCount);
end;

procedure TClassExtractionModelTests.CheckAllSkipsDisabled;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cBasis);
  mModel.CheckAll(True);
  Assert.AreEqual(3, FObject.CheckedCount);
  Assert.IsFalse(mModel[2].Checked);
  mModel.CheckAll(False);
  Assert.AreEqual(0, FObject.CheckedCount);
end;

procedure TClassExtractionModelTests.RejectsBadAndReservedNames;
var
  mModel: IAtlasClassExtractionModel;
  mSubject: string;
begin
  mModel := Prepared(cBasis);
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.None, mModel.Validate);
  mModel.Name := '1Kunde';
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.BadName, mModel.Validate(mSubject));
  Assert.AreEqual('1Kunde', mSubject);
  mModel.Name := 'begin';
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.BadName, mModel.Validate);
  mModel.Name := '';
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.BadName, mModel.Validate);
  mModel.Name := '  IKunde  ';
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.None, mModel.Validate);
end;

procedure TClassExtractionModelTests.RejectsNameOfClass;
begin
  Prepared(cBasis).Name := 'tkunde';
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.SameName, FModel.Validate);
end;

procedure TClassExtractionModelTests.NeedsOneMember;
var
  mSubject: string;
begin
  Prepared(cBasis).CheckAll(False);
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.NoMembers, FModel.Validate(mSubject));
  Assert.AreEqual('', mSubject);
end;

procedure TClassExtractionModelTests.RejectsBadUnitName;
var
  mSubject: string;
begin
  Prepared(cBasis).TargetUnit := 'Kunden..Daten';
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.BadUnit, FModel.Validate(mSubject));
  Assert.AreEqual('Kunden..Daten', mSubject);
  FModel.TargetUnit := 'Kunden.Schnittstellen';
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.None, FModel.Validate);
end;

procedure TClassExtractionModelTests.RequestJsonCarriesCheckedIds;
var
  mRequest: TJSONObject;
begin
  Prepared(cBasis).SetChecked(3, True);
  FModel.Name := ' IKundeDaten ';
  FModel.TargetUnit := 'Kunden.Schnittstellen';
  mRequest := FObject.RequestJson;
  try
    Assert.AreEqual('{"name":"IKundeDaten","unit":"Kunden.Schnittstellen","members":[2,3,7]}', mRequest.ToJSON);
  finally
    mRequest.Free;
  end;
end;

procedure TClassExtractionModelTests.EmptyAnswerGivesEmptyModel;
begin
  FObject := TAtlasClassExtractionModel.Create(nil);
  FModel := FObject;
  Assert.AreEqual(0, Integer(FModel.Count));
  Assert.AreEqual('', FModel.Name);
  Assert.AreEqual<TAtlasExtractionProblem>(TAtlasExtractionProblem.BadName, FModel.Validate);
end;

procedure TClassExtractionModelTests.OwnUnitMeansSameUnit;
var
  mRequest: TJSONObject;
begin
  Prepared(cBasis).TargetUnit := 'kunden';
  Assert.AreEqual('', FModel.Target);
  mRequest := FObject.RequestJson;
  try
    Assert.AreEqual('', mRequest.GetValue('unit').Value);
  finally
    mRequest.Free;
  end;
end;

procedure TClassExtractionModelTests.LoadsSuperclassModesAndTarget;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cSuper);
  Assert.AreEqual('ExportBase', mModel.TargetUnit);
  Assert.AreEqual('ExportBase', mModel.Target);
  Assert.AreEqual('field', mModel[0].Kind);
  Assert.IsTrue(mModel.HasModes);
  Assert.IsTrue(mModel.HasNeeds);
  Assert.IsTrue(mModel[2].Abstract);
  // Der Server darf abstract nur setzen, wo canAbstract gilt.
  Assert.IsFalse(mModel[3].Abstract);
  Assert.AreEqual(1, Integer(Length(mModel[2].Needs)));
  Assert.AreEqual(2, mModel[2].Needs[0]);
end;

procedure TClassExtractionModelTests.AbstractOnlyWhereAllowed;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cSuper);
  mModel.SetAbstract(3, True);
  Assert.IsFalse(mModel[3].Abstract);
  mModel.SetAbstract(1, True);
  Assert.IsTrue(mModel[1].Abstract);
  mModel.SetAbstract(2, False);
  Assert.IsFalse(mModel[2].Abstract);
  mModel.SetAbstract(-1, True);
  mModel.SetAbstract(99, True);
end;

procedure TClassExtractionModelTests.ReportsMissingDependency;
var
  mModel: IAtlasClassExtractionModel;
  mSubject, mMember, mNeeded: string;
begin
  mModel := Prepared(cSuper);
  mModel.SetChecked(1, True);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.MissingDependency), Ord(mModel.Validate(mSubject)));
  Assert.AreEqual('Helper', mSubject);
  Assert.IsTrue(mModel.MissingDependency(mMember, mNeeded));
  Assert.AreEqual('Helper', mMember);
  Assert.AreEqual('FItems', mNeeded);
  mModel.SetChecked(0, True);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.None), Ord(mModel.Validate));
  Assert.IsFalse(mModel.MissingDependency(mMember, mNeeded));
  Assert.AreEqual('', mMember);
end;

procedure TClassExtractionModelTests.AbstractMethodNeedsNothing;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cSuper);
  // Run wandert nur abstrakt: Helper muss nicht mit.
  mModel.SetChecked(2, True);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.None), Ord(mModel.Validate));
  mModel.SetAbstract(2, False);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.MissingDependency), Ord(mModel.Validate));
end;

procedure TClassExtractionModelTests.TakesDependenciesTransitively;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cSuper);
  mModel.SetChecked(2, True);
  mModel.SetAbstract(2, False);
  Assert.AreEqual(2, mModel.TakeDependencies);
  Assert.IsTrue(mModel[1].Checked);
  Assert.IsTrue(mModel[0].Checked);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.None), Ord(mModel.Validate));
  Assert.AreEqual(0, mModel.TakeDependencies);
end;

procedure TClassExtractionModelTests.RequestJsonCarriesAbstractIds;
var
  mModel: IAtlasClassExtractionModel;
  mRequest: TJSONObject;
begin
  mModel := Prepared(cSuper);
  mRequest := FObject.RequestJson;
  try
    // Nichts angehakt: kein abstract.
    Assert.IsNull(mRequest.GetValue('abstract'));
  finally
    mRequest.Free;
  end;
  mModel.SetChecked(2, True);
  mModel.SetChecked(3, True);
  mRequest := FObject.RequestJson;
  try
    Assert.AreEqual('{"name":"TExportBase","unit":"ExportBase","members":[3,4],"abstract":[3]}', mRequest.ToJSON);
  finally
    mRequest.Free;
  end;
end;

procedure TClassExtractionModelTests.MoveUpPicksOneTarget;
var
  mModel: IAtlasClassExtractionModel;
  mRequest: TJSONObject;
  mSubject: string;
begin
  mModel := Prepared(cMoveUp);
  Assert.IsTrue(mModel.IsMove);
  Assert.AreEqual('Fill', mModel.Source.MemberName);
  Assert.AreEqual('up', mModel.Source.Direction);
  Assert.AreEqual(2, mModel.TargetCount);
  Assert.AreEqual('Basis', mModel.Targets[0].UnitName);
  Assert.AreEqual('overrideSiblings', mModel.Source.OptionKind);
  Assert.IsTrue(mModel.Option);
  // Kein Name noetig, aber Fill braucht FItems.
  Assert.AreEqual(Ord(TAtlasExtractionProblem.MissingDependency), Ord(mModel.Validate(mSubject)));
  mModel.SetChecked(0, True);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.None), Ord(mModel.Validate));
  // Nur ein Vorfahr waehlbar.
  mModel.SetTargetChecked(1, True);
  Assert.AreEqual(1, Integer(Length(FObject.CheckedTargets)));
  Assert.AreEqual('TRoot', FObject.CheckedTargets[0]);
  mModel.Option := False;
  mRequest := FObject.RequestJson;
  try
    Assert.AreEqual('{"members":[0,2],"targets":["TRoot"],"option":false}', mRequest.ToJSON);
  finally
    mRequest.Free;
  end;
end;

procedure TClassExtractionModelTests.MoveDownTakesSeveralTargets;
var
  mModel: IAtlasClassExtractionModel;
  mRequest: TJSONObject;
begin
  mModel := Prepared(cMoveDown);
  Assert.IsTrue(mModel.Source.MultiTarget);
  Assert.IsFalse(mModel.Source.NeedsRequired);
  // Show benutzt FData, das oben bleiben darf.
  Assert.AreEqual(Ord(TAtlasExtractionProblem.None), Ord(mModel.Validate));
  mModel.SetTargetChecked(1, False);
  Assert.AreEqual(1, Integer(Length(FObject.CheckedTargets)));
  mModel.SetTargetChecked(0, False);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.NoTarget), Ord(mModel.Validate));
  mModel.SetTargetChecked(1, True);
  mModel.Option := True;
  mRequest := FObject.RequestJson;
  try
    Assert.AreEqual('{"members":[1],"targets":["TOther"],"option":true}', mRequest.ToJSON);
  finally
    mRequest.Free;
  end;
end;

procedure TClassExtractionModelTests.LoadsExtractClassFieldAndNotes;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cExtract);
  Assert.IsTrue(mModel.Source.WithField);
  Assert.AreEqual('FStrasse_', mModel.Field.Name);
  Assert.IsFalse(mModel.Field.RewriteCallers);
  Assert.AreEqual('nutzt auch FOrt', mModel[3].Note);
  Assert.AreEqual('virtual', mModel[6].Reason);
  Assert.AreEqual(1, FObject.CheckedCount);
  Assert.IsFalse(Prepared(cBasis).Source.WithField);
end;

procedure TClassExtractionModelTests.CheckingFieldChecksItsUsers;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cExtract);
  mModel.SetChecked(2, True);
  // FormatAdresse und Ort benutzen nur gewählte Felder; Anschrift nutzt auch FName, Show ist gesperrt.
  Assert.IsTrue(mModel[3].Checked);
  Assert.IsTrue(mModel[4].Checked);
  Assert.IsFalse(mModel[5].Checked);
  Assert.IsFalse(mModel[6].Checked);
  // Über mehrere Stufen: Mit FName nutzt Anschrift nur Gewähltes (FormatAdresse ist jetzt gewählt).
  mModel.SetChecked(0, True);
  Assert.IsTrue(mModel[5].Checked);
end;

procedure TClassExtractionModelTests.UncheckingFieldKeepsUsers;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cExtract);
  mModel.SetChecked(2, True);
  mModel.SetChecked(2, False);
  // Abwählen nimmt nichts zurück; die Prüfung meldet die fehlende Abhängigkeit.
  Assert.IsTrue(mModel[3].Checked);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.MissingDependency), Ord(mModel.Validate));
  // Eine Methode anhaken hakt nichts weiter an.
  mModel := Prepared(cExtract);
  mModel.SetChecked(5, True);
  Assert.IsFalse(mModel[0].Checked);
  Assert.IsFalse(mModel[3].Checked);
end;

procedure TClassExtractionModelTests.SuperclassFieldChecksNothingElse;
var
  mModel: IAtlasClassExtractionModel;
begin
  mModel := Prepared(cSuper);
  mModel.CheckAll(False);
  mModel.SetChecked(0, True);
  Assert.IsFalse(mModel[1].Checked);
end;

/// <summary>Feld AName ohne „Aufrufer umschreiben“.</summary>
function FieldOf(const AName: string): TAtlasExtractionField;
begin
  Result := Default(TAtlasExtractionField);
  Result.Name := AName;
end;

procedure TClassExtractionModelTests.RejectsBadFieldName;
var
  mModel: IAtlasClassExtractionModel;
  mSubject: string;
begin
  mModel := Prepared(cExtract);
  Assert.AreEqual(Ord(TAtlasExtractionProblem.None), Ord(mModel.Validate));
  mModel.Field := FieldOf('1Adresse');
  Assert.AreEqual(Ord(TAtlasExtractionProblem.BadField), Ord(mModel.Validate(mSubject)));
  Assert.AreEqual('1Adresse', mSubject);
  mModel.Field := FieldOf(' begin ');
  Assert.AreEqual(Ord(TAtlasExtractionProblem.BadField), Ord(mModel.Validate));
  mModel.Field := FieldOf(' FAdresse ');
  Assert.AreEqual(Ord(TAtlasExtractionProblem.None), Ord(mModel.Validate));
end;

procedure TClassExtractionModelTests.RequestJsonCarriesFieldAndRewrite;
var
  mField: TAtlasExtractionField;
  mModel: IAtlasClassExtractionModel;
  mRequest: TJSONObject;
begin
  mModel := Prepared(cExtract);
  mModel.Name := 'TKundenAdresse';
  mField := FieldOf(' FAdresse');
  mField.RewriteCallers := True;
  mModel.Field := mField;
  mModel.SetChecked(2, True);
  mRequest := FObject.RequestJson;
  try
    Assert.AreEqual('{"name":"TKundenAdresse","unit":"","field":"FAdresse","rewriteCallers":true,' +
      '"members":[1,2,3,4]}', mRequest.ToJSON);
  finally
    mRequest.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TClassExtractionModelTests);

end.
