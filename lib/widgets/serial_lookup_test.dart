import 'package:flutter/material.dart';

void main() {
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: Row(
            children: [
              SizedBox(
                height: 52,
                width: 200,
                child: TextField(
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey,
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                  ),
                ),
              ),
              SizedBox(width: 10),
              Container(height: 52, width: 52, color: Colors.green),
            ],
          ),
        ),
      ),
    ),
  );
}
