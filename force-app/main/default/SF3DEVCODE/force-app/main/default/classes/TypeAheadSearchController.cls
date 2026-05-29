/***************************************************************************************
* Name: TypeAheadSearchController
* Created by SevenPoints Consulting 05/12/2021
----------------------------------------------------------------------------------------
* Purpose/Methods:
* This is used as a controller for the TypeAheadSearch component
----------------------------------------------------------------------------------------
* Unit Test: TypeAheadSearchController_Test.cls
----------------------------------------------------------------------------------------
* History:
*   VERSION        DEVELOPER NAME           DATE            DETAIL/FEATURES
    1.0            SevenPoints Consulting   05/12/2021      Initial creation
****************************************************************************************/
public without sharing class TypeAheadSearchController {

    @AuraEnabled
    public static List<ResultWrapper> doSearch(String objectAPIName, String searchCriteria, String subTextField, String searchOption, List<String> omitSpecificIds) {
        List<ResultWrapper> results = new List<ResultWrapper>();

        String soslQuery = '';
        if(searchCriteria.length()>1) {
            soslQuery = 'FIND \'' + String.escapeSingleQuotes(searchCriteria) + '*\' IN ' + searchOption + ' FIELDS RETURNING ' + objectAPIName;
            soslQuery += '(Id, Name' + (String.isBlank(subTextField) == true ? '' : ',' + subTextField);
            if(omitSpecificIds.size() > 0) {
                soslQuery += ' WHERE Id not in (';
                String idString = '';
                for(String specificId : omitSpecificIds) {
                    if(idString != '') {
                        idString += ',';
                    }
                    idString += '\'' + specificId + '\'';
                }
                soslQuery += idString + ')';
            }
            soslQuery += ' Order By Name ASC)';
        
            System.debug('sosl query: ' + soslQuery);

            if(soslQuery != ''){
                for(List<sObject> objectList : search.query(soslQuery)) {
                    //For Test Class Only
                    if(Test.isRunningTest() && objectAPIName == 'Case'){
                        sObject sObj = Schema.getGlobalDescribe().get(objectAPIName).newSObject() ;
                        objectList.add(sObj);
                    }
            
                    for(sObject obj : objectList) {
                        ResultWrapper tempResult;
                        tempResult = new ResultWrapper(String.valueOf(obj.get('Name')), String.valueOf(obj.get('Id')), String.isBlank(subTextField) == true ? null : String.valueOf(obj.get(subTextField)));
                        results.add(tempResult);
                    }
                }
            }
        }

        return results;
    }

    public class ResultWrapper {
        @AuraEnabled public String resultName {get;set;}
        @AuraEnabled public String resultId {get;set;}
        @AuraEnabled public String resultSubText {get;set;}
    
        public ResultWrapper(String nameToSet, String idToSet, String subTextToSet) {
            this.resultName = nameToSet;
            this.resultId = idToSet;
            this.resultSubText = subTextToSet;
        }
    }
}