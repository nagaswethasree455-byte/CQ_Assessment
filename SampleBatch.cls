public with sharing class Sample implements Database.Batchable<SObject>, Database.Stateful {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        PartSyncPermissionUtil.enforceExecutionPermission();

        return Database.getQueryLocator(
            'SELECT Id, Name, Part_Number__c, Active__c, Product__c ' +
            'FROM SQX_Part__c ' +
            'WHERE Active__c = TRUE AND Product__c = NULL'
        );
    }

    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        List<SQX_Part__c> parts = (List<SQX_Part__c>) scope;
        if (parts.isEmpty()) return;

        Set<String> productCodes = new Set<String>();
        Set<String> productNames = new Set<String>();

        for (SQX_Part__c p : parts) {
            if (p.Part_Number__c != null) productCodes.add(p.Part_Number__c);
            if (p.Name != null) productNames.add(p.Name);
        }

        Map<String, Product2> productsByCode = new Map<String, Product2>();
        Map<String, Product2> productsByName = new Map<String, Product2>();

        if (!productCodes.isEmpty() || !productNames.isEmpty()) {
            for (Product2 prod : [
                SELECT Id, Name, ProductCode
                FROM Product2
                WHERE ProductCode IN :productCodes
                OR Name IN :productNames
            ]) {
                if (prod.ProductCode != null)
                    productsByCode.put(prod.ProductCode, prod);

                if (prod.Name != null)
                    productsByName.put(prod.Name, prod);
            }
        }

        List<Product2> newProducts = new List<Product2>();
        Map<String, Id> createdByCode = new Map<String, Id>();
        Map<String, Id> createdByName = new Map<String, Id>();

        for (SQX_Part__c p : parts) {
            Boolean exists =
                (p.Part_Number__c != null && productsByCode.containsKey(p.Part_Number__c)) ||
                (p.Name != null && productsByName.containsKey(p.Name));

            if (!exists) {
                if (p.Part_Number__c != null && !createdByCode.containsKey(p.Part_Number__c)) {
                    newProducts.add(new Product2(
                        Name = p.Name,
                        ProductCode = p.Part_Number__c,
                        IsActive = true
                    ));
                    createdByCode.put(p.Part_Number__c, null);

                } else if (p.Part_Number__c == null && p.Name != null &&
                           !createdByName.containsKey(p.Name)) {
                    newProducts.add(new Product2(
                        Name = p.Name,
                        IsActive = true
                    ));
                    createdByName.put(p.Name, null);
                }
            }
        }

        if (!newProducts.isEmpty()) {
            insert newProducts;
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Part → Product Sync Batch Completed Successfully.');
    }
}
